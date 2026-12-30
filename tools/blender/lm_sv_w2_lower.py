# Rochester High Street from George Lane to College Yard and Chertsey's Gate, corrected against a Street View survey (Dec 2026).
# Street View was looked at only: shapes, colours and sizes are by eye and from the mapped outlines; no texture, tracing or
# lettering comes from a picture, and today's shops have trade words. Same kit as rc_east.py (rc_kit.py), whose tea house and
# drapers are repeated here unchanged.
#
# Run: blender-launcher.exe --background --python <abs>/tools/blender/lm_sv_w2_lower.py [-- group group ...]
# Writes assets/models/sx_<group>.glb and sx_<group>_far.glb, tools/blender/lm_sv_w2_lower.json (lettering and lanterns for
# scripts/lm_sv_roch_west2.gd) and lm_sv_w2_lower.log (triangles of every building).
import bpy, json, math, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import rc_kit as K
importlib.reload(K)
from rc_kit import Frame, Op, body, roof

MODELS = os.path.join(os.path.dirname(os.path.dirname(HERE)), "assets", "models")


def quad(F, pts):
    """Four corners in the order the roofs want: front left, front right, back right, back left."""
    q = sorted(pts, key=lambda p: F.loc(p)[1])
    a, b = sorted(q[:2], key=lambda p: F.loc(p)[0]), sorted(q[2:], key=lambda p: F.loc(p)[0])
    return [a[0], a[1], b[1], b[0]]


def back(F, x, y):
    g = F.game(x, y, 0)
    return (g[0], g[2])


def sashes(F, mat, x0, x1, z0, z1, rows, t=0.16, **kw):
    """A wall with rows of sash windows: rows = [(z, height, [centres], width, nx, nz)]."""
    ops = []
    for z, h, cs, w, nx, nz in rows:
        ops += [(Op(c, w, z, h, kw.get("arch", ""), kw.get("rise", 0)), nx, nz) for c in cs]
    F.wall(mat, x0, x1, z0, z1, [o for o, _, _ in ops], t=t, reveal=kw.get("reveal"))
    for o, nx, nz in ops:
        F.sash(o, kw.get("col", WHITE), nx, nz, kw.get("sill", STONE), t=t, head=kw.get("head"))
    return [o for o, _, _ in ops]

WHITE, STONE, IRON, GOLD = "#ecebe4", "#d9d2bf", "#1b1c1e", "#b8944e"
NAVYF = "#1f2632"
LEFT, RIGHT = (-1857.2, -44.1), (-1836.9, -8.7)      # the Guildhall side's one straight front, George Lane to the Corn Exchange


# ------------------------------------------------------------------------------ small parts used by several fronts

def part(L, x0, x1, Y):
    """A frame of its own for the stretch x0..x1 of a longer front."""
    return Frame(back(L, x0, 0), back(L, x1, 0), back(L, (x0 + x1) / 2, 4), Y)


def block(mat, F, D, E, left=None, right=None, cop="#8f8a80", lift=0.0):
    """Side and back walls behind a front, a flat roof out of sight and a thin coping."""
    r = [back(F, 0, 0), back(F, F.W, 0), back(F, F.W, D), back(F, 0, D)]
    body(mat, r, F.y0 - 1.4, F.y0 + E, skip=[(r[0], r[1])], edges={(r[0], r[3]): left or mat, (r[1], r[2]): right or mat}, cap="#4a4d50")
    F.box(cop, 0, F.W, E, E + 0.09, 0.07, 0.32, "FKLRTB", always=True)


def lintels(F, ops, col="#e6e4dc", h=0.3, splay=0.13, out=0.03):
    """Flat splayed heads."""
    if K.FAR:
        return
    for o in ops:
        F.f(col, [(o.x0 - 0.05, -out, o.z1), (o.x1 + 0.05, -out, o.z1), (o.x1 + 0.05 + splay, -out, o.z1 + h), (o.x0 - 0.05 - splay, -out, o.z1 + h)])


def light(F, o, col, mull=(), nx=0, nz=0, y=0.14, lit=None, tr=None, sill=None, glass="rc_glass"):
    """A window of fixed or casement lights: thick mullions at the given parts of its width, `tr` a transom."""
    if K.FAR:
        return
    lit = K.rng.random() < 0.4 if lit is None else lit
    F.pane((glass, "#ffb868" if lit else "#000000"), o, y)
    F.frame(o, col, y, 0.075, 0.06)
    F.bars(o, col, y, nx, nz, 0.03, 0.03)
    for m in mull:
        x = o.x0 + o.w * m
        F.box(col, x - 0.045, x + 0.045, o.z0, o.z1 + (o.rise * 0.8 if 0.2 < m < 0.8 else 0), 0.07 - y, y, "FLR")
    if tr:
        z = o.z0 + o.h * tr
        F.box(col, o.x0, o.x1, z - 0.045, z + 0.045, 0.07 - y, y, "FTB")
    if sill:
        F.box(sill, o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.09, y)


def bay(F, pts, z0, z1, wins, mat, col, nx=1, nz=2, trim=None, margin=0.12, lead="#5c6064", lit=None, soffit=None):
    """A bay standing out of the wall on the plan points pts [(x, y)], y negative, with one window in every side."""
    if K.FAR:
        o = -min(p[1] for p in pts) * 0.75
        F.box(mat, pts[0][0], pts[-1][0], z0, z1, o, always=True)
        for z, h in wins:
            F.rect(("rc_glass", "#000000"), pts[1][0], pts[-2][0], z, z + h, -o - 0.03)
        return
    for p, q in zip(pts, pts[1:]):
        B = Frame(back(F, *p), back(F, *q), back(F, (p[0] + q[0]) / 2, 4), F.y0)
        w = B.W
        ops = [Op(w / 2, w - 2 * margin, z, h) for z, h in wins]
        B.wall(mat, 0, w, z0, z1, ops, t=0.08)
        for o in ops:
            light(B, o, col, (), max(0, int(round(o.w / 0.42)) - 1) if nx else 0, nz, 0.08, lit)
        if trim:
            for z, h, u in ((z0, 0.12, 0.05), (z1 - 0.14, 0.14, 0.08)):
                B.box(trim, -0.03, w + 0.03, z, z + h, u)
    F.f(lead, [(x, y, z1) for x, y in pts])
    F.f(soffit or mat, [(x, y, z0) for x, y in pts][::-1])


def bow(c, half, out, n=6, rim=0.0):
    """Points of a bowed front, left to right."""
    return [(c - half * math.cos(math.pi * i / n), -rim - out * math.sin(math.pi * i / n)) for i in range(n + 1)]


def bow_slab(F, mat, c, half, out, z0, z1, n=8):
    """A solid course on a bowed plan."""
    if K.FAR:
        F.box(mat, c - half, c + half, z0, z1, out * 0.8, always=True)
        return
    p = bow(c, half, out, n)
    for (a, b), (d, e) in zip(p, p[1:]):
        F.f(mat, [(a, b, z0), (d, e, z0), (d, e, z1), (a, b, z1)])
    F.f(mat, [(x, y, z1) for x, y in p])
    F.f(mat, [(x, y, z0) for x, y in p][::-1])


def canted(c, w0, w1, out):
    return [(c - w0, 0), (c - w1, -out), (c + w1, -out), (c + w0, 0)]


def bow_rail(F, c, half, out, z, h, balls=True):
    """An iron balcony, curved in plan, with a row of gilt balls."""
    if K.FAR:
        F.box(IRON, c - half, c + half, z, z + 0.12, out * 0.8, always=True)
        return
    p = bow(c, half, out, 10)
    F.f(IRON, [(x, y, z) for x, y in p])
    F.f(IRON, [(x, y, z - 0.07) for x, y in p][::-1])
    for (a, b), (d, e) in zip(p, p[1:]):
        F.f(IRON, [(a, b, z - 0.07), (d, e, z - 0.07), (d, e, z), (a, b, z)])
        for zz in (z + 0.1, z + h):
            F.beam(IRON, (a, b, zz), (d, e, zz), 0.03)
    q = bow(c, half, out, 20)
    for i, (a, b) in enumerate(q):
        F.f(IRON, [(a - 0.012, b, z), (a + 0.012, b, z), (a + 0.012, b, z + h), (a - 0.012, b, z + h)])
        if balls and i % 2 == 1:
            F.blob("#c9a24c", a, b - 0.015, z + h * 0.72, 0.05)


def scroll_console(F, x, z0, z1, col, w=0.26, out=0.36):
    F.box(col, x - w / 2, x + w / 2, z0, z1, out)
    for z, r in ((z0 + 0.13, 0.12), (z1 - 0.13, 0.14)):
        F.disc(col, x, z, w * 0.42, r, out + 0.05, 10, 0.05)


def plants(F, x0, x1, z, out, n, cols=("#4f7440", "#5f8a48", "#3f6236", "#6f9a55", "#c0566a"), r=(0.09, 0.19), drop=0.0):
    if K.FAR:
        F.box("#4f7440", x0, x1, z, z + 0.25, out + 0.1, always=True)
        return
    for i in range(n):
        F.blob(K.rng.choice(cols), x0 + (x1 - x0) * (i + 0.5) / n, -out + K.rng.uniform(-0.1, 0.1), z + K.rng.uniform(-drop, 0.16), K.rng.uniform(*r))


# ------------------------------------------------------------------------------ Guildhall side: George Lane to the Corn Exchange

def lantern_vaults():     # corner pub: one wide three-part window under three small sashes, teal-blue front
    Y = 7.65
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR = part(L, 0, 6.2, Y), "rc_brick_rb"
    W, E, D = F.W, 9.9, 12.0
    corner, far_end = LEFT, (-1834.3, -58.6)
    S = Frame(corner, far_end, back(F, 5, 5), Y - 0.25)
    side = lambda d: (corner[0] + (far_end[0] - corner[0]) / S.W * d, corner[1] + (far_end[1] - corner[1]) / S.W * d)
    r = [corner, back(F, W, 0), back(F, W, D), side(D)]
    body(BR, r, Y - 1.4, Y + E, skip=[(r[0], r[1]), (r[0], r[3])], cap="#4a4d50")
    F.box("#6f5a4c", 0, W, E, E + 0.09, 0.05, 0.32, "FKLRTB", always=True)
    rear = [side(D), back(L, 34.4, 11.0), back(L, 34.4, 24.2), back(L, 30.2, 22.9), back(L, 17.7, 27.6), back(L, 9.1, 27.2), far_end]
    body("rc_brick_br", rear, Y - 1.4, Y + 6.0, skip=[(rear[0], rear[-1])], cap="#4a4d50")
    TE, DK = "#274a58", "#1f2b32"
    F.shopfront(0, W, 3.8, TE, DK, [("w", 1.0), ("w", 1.0), ("d", 0.95), ("w", 1.0), ("w", 1.0)], "", "#d9b45c", fh=0.62, size=0.34, riser=0.75,
                back="#5b3324", goods=["#c2542a", "#d8772f", "#a83a26", "#e0a040", "#7a3a24"], trim="#386272", cornice="#1b262c", dcol="#234552", mull=0)
    F.text("THE LANTERN", 1.45, 3.44, 0.2, 0.32, "#d9b45c", 2.3)
    F.text("VAULTS", 4.75, 3.44, 0.2, 0.32, "#d9b45c", 2.0)
    if not K.FAR:                                              # shield over the door
        F.f("#2b3f52", [(3.1 + x, -0.2, 2.98 + z) for x, z in ((-0.24, 0.42), (-0.24, 0.05), (0, -0.22), (0.24, 0.05), (0.24, 0.42))])
        F.disc("#c9a24c", 3.1, 3.14, 0.12, 0.14, 0.215, 8, 0.01)
    c, WH = 3.1, "#d8c79c"                                     # cream stone
    mid, sl, sr = Op(c, 0.9, 5.1, 1.45, "round"), Op(c - 0.9, 0.5, 5.1, 1.3), Op(c + 0.9, 0.5, 5.1, 1.3)
    top = [Op(x, 0.85, 8.0, 1.15) for x in (1.15, 3.1, 5.05)]
    F.wall(BR, 0, W, 3.8, E, [mid, sl, sr] + top)
    F.sash(mid, WHITE, 2, 3, None)
    for o in (sl, sr):
        F.sash(o, WHITE, 0, 3, None)
        F.box(WH, o.x0 - 0.12, o.x1 + 0.12, o.z1, o.z1 + 0.3, 0.14)
        F.box(WH, o.x0 - 0.16, o.x1 + 0.16, o.z1 + 0.3, o.z1 + 0.4, 0.24)
    F.arch_band(WH, mid, 0.2, 0.1, foot=False)
    for x in (sl.x0 - 0.09, sl.x1 + 0.09, sr.x0 - 0.09, sr.x1 + 0.09):
        F.box(WH, x - 0.1, x + 0.1, 5.1, 6.42, 0.12)
    F.box(WH, sl.x0 - 0.28, sr.x1 + 0.28, 4.92, 5.1, 0.24)
    for o in top:
        F.sash(o, nx=1, nz=1, head="rc_brick_red")
    F.pipe(W - 0.1, 0.2, E - 0.4)
    F.hanging(W - 0.45, 6.75, 0.6, 1.0, 1.3, "#1f3b34", "LANTERN VAULTS", size=0.15,
              art=[("#c98f2e", 0.33, 0.44, 0.14, 12), ("#7a3524", 0.24, 0.34, 0.12, 12), ("#e8c878", 0.1, 0.18, 0.12, 6)])
    F.lantern(0.5, 4.75, 0.75)
    # the lane: the front turns the corner, then plain brick with a few sashes; a lower wing behind
    SW, near = S.W, S.W - 3.4
    S.shopfront(near, SW, 4.05, TE, DK, [("w", 1.2), ("w", 1.2)], "", fh=0.62, back="#5b3324", goods=["#c2542a", "#d8772f", "#a83a26"], trim="#386272", cornice="#1b262c", riser=0.8)
    S.wall(BR, near, SW, 4.05, E + 0.25)
    S.box(WHITE, SW - 2.6, SW - 0.9, 5.35, 5.72, 0.04)
    S.box(IRON, SW - 2.54, SW - 0.96, 5.39, 5.68, 0.05)
    S.text("GEORGE LANE", SW - 1.75, 5.53, 0.06, 0.17, "#f0eee6", 1.4)
    m = SW - D
    sashes(S, BR, m, near, -0.8, E + 0.25, [(1.3, 1.6, (near - 2.0, near - 5.8), 0.95, 1, 3), (4.9, 1.6, (near - 2.0, near - 5.8), 0.95, 1, 3), (8.0, 1.2, (near - 2.0,), 0.95, 1, 1)])
    sashes(S, "rc_brick_br", 0, m, -0.8, 6.25, [(1.3, 1.6, [m - 2.2 - i * 3.6 for i in range(4)], 0.95, 1, 3), (4.0, 1.4, [m - 2.2 - i * 3.6 for i in range(4)], 0.95, 1, 3)])
    S.box("#6f5a4c", m, SW, E + 0.25, E + 0.34, 0.05, 0.3, "FKLRTB", always=True)
    S.chimney(BR, m + 1.0, 1.2, E, E + 3.0, 1.5, 0.7, 4)


def antiques2():          # warm brick, flat coping, a bright cobalt shopfront
    Y = 7.52
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR, W, E = part(L, 6.2, 13.0, Y), "rc_brick_or", 6.8, 9.9
    block(BR, F, 11.5, E, right="rc_render", cop="#77685a")
    BL = "#1f4fae"
    F.shopfront(0, W, 3.7, BL, BL, [("w", 2.5), ("d", 0.95), ("w", 2.5)], "ANTIQUES & CURIOS", "#e2bf5e", size=0.36, back="#c9b79a", trim="#2a5cc0", cornice="#17191d", mull=0, lights=0, dcol="#1a3f8a",
                goods=["#a84a3c", "#d8c48a", "#5a7f8c", "#e6e0d2", "#8a5a2c", "#c98a3a"])
    xs = (1.2, 3.4, 5.6)
    ops = sashes(F, BR, 0, W, 3.7, E, [(4.6, 1.95, xs, 1.25, 0, 1), (7.85, 1.25, xs, 1.15, 0, 1)], sill="#cfcabc")
    if not K.FAR:
        for o in ops:
            F.rect("rc_brick_red", o.x0 - 0.12, o.x1 + 0.12, o.z1, o.z1 + 0.26, -0.012)
    F.box("rc_brick_red", 0, W, E - 0.4, E - 0.28, 0.04)
    F.pipe(0.15, 0.2, E - 0.2)
    F.chimney(BR, 0.7, 4.5, E - 0.4, E + 1.6, 1.4, 0.7, 4)


def stone_cafe():         # the tallest front here: three arches between marble columns, two bowed windows, balustrade, gable
    Y = 7.48
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, W, H = part(L, 13.0, 20.8, Y), 7.8, 11.3
    ST, SM, SD = "sx_honey", "#f0dcb8", "#d2b88e"
    block(ST, F, 11.5, H, left="rc_render", right="rc_ochre", cop=SM)
    a1, a2, a3 = Op(1.62, 1.75, 0.02, 2.55, "round"), Op(4.2, 1.75, 0.02, 2.55, "round"), Op(6.62, 1.15, 0.02, 2.6, "round")
    F.wall(ST, 0, W, -0.6, 4.7, [a1, a2, a3], t=0.4)
    PK = "#dfa3b4"
    if not K.FAR:
        F.pane(("rc_inside", "#c08a98"), a1, 0.62)                # the pink door and its side lights
        F.frame(a1, PK, 0.4, 0.09, 0.08)
        d = Op(1.62, 1.0, 0.02, 2.15)
        F.rect("#efd3d9", d.x0, d.x1, d.z0, d.z1, 0.34)
        for i in (0, 1):
            for z0, z1 in ((0.25, 0.75), (0.95, 1.35), (1.5, 2.0)):
                F.rect(("rc_glass", "#ffb870"), d.x0 + 0.12 + 0.42 * i, d.x0 + 0.46 + 0.42 * i, z0, z1, 0.33)
        F.box(PK, a1.x0, a1.x1, 2.17, 2.3, -0.3, 0.42, "FTB")
        F.rect(("rc_glass", "#ffb870"), a1.x0 + 0.09, a1.x1 - 0.09, 2.3, 2.56, 0.41)
        F.rect(PK, a2.x0, a2.x1, 0.02, 0.62, 0.36)                # the pink window
        F.display(Op(4.2, 1.75, 0.62, 1.95, "round"), 0.4, "#b77a88", ["#e8c8d0", "#d892a8", "#f0e8e0", "#c86a86"], 0.6)
        F.frame(Op(4.2, 1.75, 0.62, 1.95, "round"), PK, 0.4, 0.1, 0.08)
        F.box(PK, a2.x0, a2.x1, 2.17, 2.3, -0.3, 0.42, "FTB")
        F.disc(PK, 4.2, 2.86, 0.42, 0.28, -0.33, 12, 0.02)
    F.door(a3, "#20302a", 0.4)
    for o in (a1, a2, a3):
        F.arch_band(SM, o, 0.16, 0.08, foot=False)
        F.box(SM, o.x0 - 0.2, o.x0, 2.45, 2.62, 0.14)
        F.box(SM, o.x1, o.x1 + 0.2, 2.45, 2.62, 0.14)
        if not K.FAR:                                             # fat voussoirs, every other one standing out
            R = o.w / 2
            n = 9
            for i in range(0, n, 2):
                t0, t1 = math.pi * (i + 0.08) / n, math.pi * (i + 0.92) / n
                p = [(o.cx + r * math.cos(t), o.z1 + r * math.sin(t)) for r, t in ((R + 0.1, t0), (R + 0.45, t0), (R + 0.45, t1), (R + 0.1, t1))]
                F.f(SM, [(x, -0.2, z) for x, z in p])
                for q0, q1 in zip(p, p[1:] + p[:1]):
                    F.f(SD, [(q1[0], -0.2, q1[1]), (q0[0], -0.2, q0[1]), (q0[0], 0, q0[1]), (q1[0], 0, q1[1])])
            F.box(SM, o.cx - 0.16, o.cx + 0.16, o.top + 0.05, o.top + 0.62, 0.3)     # keystone
            F.blob(SM, o.cx, -0.3, o.top + 0.36, 0.15)
    for x in (0.33, 2.9, 5.55, W - 0.28):
        F.box(SM if x < 6 else "#8a5a48", x - 0.27, x + 0.27, -0.5, 0.62, 0.34)
        F.box(SM, x - 0.24, x + 0.24, 0.62, 0.76, 0.32)
        F.cyl("#d9b9a4" if x < 6 else "#8a4c3c", x, -0.14, 0.76, 3.42, 0.17, 0.155, 12)      # pale pinkish shafts, the last one red-brown
        F.cyl(SM, x, -0.14, 3.42, 3.8, 0.16, 0.26, 8)
        F.box(SM, x - 0.27, x + 0.27, 3.8, 3.92, 0.4)
        F.lantern(x + 0.36, 1.95, 0.2, 0.42) if x in (2.9,) else None
    F.box(ST, 0, W, 3.92, 4.62, 0.3, always=True)
    F.cornice(SM, 0, W, 4.62, [(0.42, 0.12), (0.55, 0.12)], ret=False)
    F.text("THE ROSE ROOMS", 3.6, 4.27, 0.32, 0.36, "#c78c96", 4.6)
    # first floor: a bowed window at each end, a pedimented one between, flat fluted columns
    z1, z2, E = 4.86, 8.05, 11.0
    m1 = Op(W / 2, 1.05, 5.55, 1.7)
    u = [Op(x, 1.05, 8.75, 1.4) for x in (1.5, W / 2, W - 1.5)]
    F.wall(ST, 0, W, z1, H, [m1] + u, t=0.25)
    F.sash(m1, "#e6dcc6", 0, 1, SM, t=0.25)
    for o in u:
        F.sash(o, "#e6dcc6", 0, 1, SM, t=0.25)
    for c in (1.5, W - 1.5):
        bay(F, bow(c, 1.08, 0.66, 5), z1, 7.6, [(5.45, 1.8)], ST, "#f0e8d6", 0, 1, SM, 0.075, lead=SM)
        bow_slab(F, SM, c, 1.18, 0.78, 7.55, 7.7)
        bow_slab(F, ST, c, 1.02, 0.6, 7.7, 8.06)                    # curved carved parapet
        bow_slab(F, SM, c, 1.1, 0.7, 8.06, 8.16)
        if not K.FAR:
            for (x, y), r in zip(bow(c, 1.02, 0.64, 6)[1:-1], (0.09, 0.12, 0.17, 0.12, 0.09)):
                F.blob(SM, x, y, 7.88, r)
            for x, r in ((c - 0.26, 0.1), (c, 0.16), (c + 0.26, 0.1)):
                F.blob(SM, x, -0.55, 8.24, r)
    for x in (m1.x0 - 0.2, m1.x1 + 0.2):
        F.box(SM, x - 0.13, x + 0.13, 4.86, 7.4, 0.14)
        F.box(SM, x - 0.18, x + 0.18, 7.4, 7.6, 0.2)
    if not K.FAR:
        s = Op(m1.cx, 1.75, 7.72, 0.02, "seg", 0.4)
        F.box(SM, s.x0 - 0.08, s.x1 + 0.08, 7.58, 7.72, 0.3)
        F.f(ST, [(s.x0, -0.2, 7.72), (s.x1, -0.2, 7.72)] + [(x, -0.2, z) for x, z in s.curve()])
        F.arch_band(SM, s, 0.09, 0.32, foot=False)
    for x in (0.22, 2.85, W - 2.85, W - 0.22):
        F.box(SM, x - 0.17, x + 0.17, z1, H - 0.3, 0.1)
        for zc in (7.75, 10.55):
            F.box(SM, x - 0.22, x + 0.22, zc, zc + 0.22, 0.17)
    F.box(SM, 0, W, 8.25, 8.42, 0.18)
    for o in u:
        F.box(SM, o.x0 - 0.14, o.x0, o.z0 - 0.05, o.z1 + 0.1, 0.1)
        F.box(SM, o.x1, o.x1 + 0.14, o.z0 - 0.05, o.z1 + 0.1, 0.1)
        F.box(SM, o.x0 - 0.25, o.x1 + 0.25, o.z1 + 0.1, o.z1 + 0.24, 0.24)
        if o is not u[0] and not K.FAR:
            F.f(SM, [(o.x0 - 0.25, -0.24, o.z1 + 0.24), (o.x1 + 0.25, -0.24, o.z1 + 0.24), (o.cx, -0.24, o.z1 + 0.56)])
            F.f(SD, [(o.x1 + 0.25, -0.24, o.z1 + 0.24), (o.x1 + 0.25, 0, o.z1 + 0.24), (o.cx, 0, o.z1 + 0.56), (o.cx, -0.24, o.z1 + 0.56)])
            F.f(SD, [(o.cx, -0.24, o.z1 + 0.56), (o.cx, 0, o.z1 + 0.56), (o.x0 - 0.25, 0, o.z1 + 0.24), (o.x0 - 0.25, -0.24, o.z1 + 0.24)])
    F.dentils(SM, 0, W, H - 0.32, 0.3, 0.16, 0.14, 0.36)
    F.cornice(SM, 0, W, H - 0.16, [(0.36, 0.1), (0.48, 0.12)], ret=False)
    # balustrade with end blocks, and the central gable with two little round-headed windows
    zb, zt, g0, g1 = H + 0.06, H + 0.95, W / 2 - 1.05, W / 2 + 1.05
    for x0, x1 in ((0.0, g0), (g1, W)):
        F.box(SM, x0, x1, zb, zb + 0.14, 0.2, 0.1, "FKLRT", always=True)
        F.box(SM, x0, x1, zt - 0.14, zt, 0.22, 0.12, "FKLRTB", always=True)
        n = 9
        for i in range(n):                                       # turned balusters, sky between them
            x = x0 + (x1 - x0) * (i + 0.5) / n
            F.cyl(SM, x, -0.05, zb + 0.14, zb + 0.36, 0.05, 0.1, 6, cap=False)
            F.cyl(SM, x, -0.05, zb + 0.36, zt - 0.14, 0.1, 0.045, 6, cap=False)
    for c in (1.5, W - 1.5):                                     # a round-headed cap over each bow
        s = Op(c, 1.05, zt, 0.02, "seg", 0.42)
        F.f(ST, [(s.x0, -0.2, zt), (s.x1, -0.2, zt)] + [(x, -0.2, z) for x, z in s.curve()])
        F.f(ST, [(s.x1, 0.08, zt), (s.x0, 0.08, zt)] + [(x, 0.08, z) for x, z in s.curve()[::-1]])
        F.arch_band(SM, s, 0.12, 0.28, y=0.08, foot=False)
    for x in (0.24, W - 0.24):
        F.box(ST, x - 0.22, x + 0.22, zb, zt + 0.12, 0.24, 0.16, "FKLRT", always=True)
        F.cyl(SM, x, -0.04, zt + 0.12, zt + 0.42, 0.24, 0.02, 8)
    gw = [Op(W / 2 + s * 0.4, 0.56, H + 0.5, 0.62, "round") for s in (-1, 1)]
    F.wall(ST, g0, g1, H, H + 1.75, gw, y=-0.2, t=0.12)
    F.box(ST, g0, g1, H, H + 1.75, 0.2, 0.5, "KLR", always=True)
    for o in gw:
        light(F, o, "#e6dcc6", y=-0.13)
        F.arch_band(SM, o, 0.07, 0.03, y=-0.2)
    F.box(SM, g0 - 0.1, g1 + 0.1, H + 1.75, H + 1.9, 0.36, 0.5, "FKLRTB", always=True)
    s = Op(W / 2, 1.7, H + 1.9, 0.02, "seg", 0.5)
    F.f(ST, [(s.x0, -0.24, s.z0), (s.x1, -0.24, s.z0)] + [(x, -0.24, z) for x, z in s.curve()])
    F.arch_band(SM, s, 0.1, 0.12, y=-0.22, foot=False)
    # the navy house's stained side wall shows only above this front's neighbour: pipe down the joint
    F.pipe(W - 0.08, 0.2, 7.5, "#3a3a34")


def navy_house():         # narrow red brick house with a navy-grey front
    Y = 7.45
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR, W, E = part(L, 20.8, 24.5, Y), "rc_brick_red", 3.7, 8.7
    block(BR, F, 11.0, E, left="rc_ochre", cop="#8f8a80")
    NV = "#25313c"
    F.shopfront(0, W, 3.6, NV, "#4a5f6c", [("d", 0.9), ("w", 1.9)], "BOOKBINDER", "#e2dccb", size=0.26, trim="#1c252d", back="#b9ad98", lights=0, mull=2)
    if not K.FAR:                                                 # tall small-paned lights over the window
        for i in range(1, 7):
            x = 1.55 + i * 0.27
            F.rect("#1c252d", x - 0.02, x + 0.02, 2.0, 2.85, 0.045)
        F.box("#1c252d", 1.4, W - 0.24, 1.97, 2.05, -0.03, 0.1, "FTB")
    scroll_console(F, 0.14, 2.75, 3.75, "#1c252d")
    sashes(F, BR, 0, W, 3.6, E, [(4.25, 1.7, (0.98, W - 0.92), 1.0, 1, 1), (6.85, 1.1, (0.98, W - 0.92), 0.95, 1, 1)], sill="#2c2e30", head="rc_brick_or")
    F.lantern(0.35, 4.85, 0.8, 1.15)


def bay_house():          # red brick, one white small-paned oriel, a cream shopfront (its look before the scaffolding)
    Y = 7.4
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR, W, E = part(L, 24.5, 29.2, Y), "rc_brick_red", 4.7, 8.7
    block(BR, F, 11.0, E, cop="#8f8a80")
    CR = "#ece4cc"
    F.shopfront(0, W, 3.5, CR, "#f1ecdc", [("d", 0.72), ("w", 1.25), ("d", 0.8), ("w", 1.25)], "TEA ROOMS", "#3c4a3a", size=0.28, trim="#dcd2b4", back="#c9a878", dcol="#e4dbc2", cornice="#5a6064", mull=2)
    xs = (1.2, W - 1.2)
    sashes(F, BR, 0, W, 3.5, E, [(6.95, 1.1, xs, 0.95, 1, 1)], sill="#2c2e30", head="rc_brick_or")
    c = W / 2
    bay(F, canted(c, 1.4, 0.92, 0.62), 4.0, 6.45, [(4.4, 1.7)], "#eeece4", "#f2f0ea", 1, 3, "#eeece4", 0.08, lead="#6c7074", lit=True)
    if not K.FAR:                                                 # small lead roof and a moulded base
        a, b = canted(c, 1.46, 0.98, 0.7), 6.45
        t = [(c - 1.2, 0, 6.85), (c + 1.2, 0, 6.85)]
        F.f("#6c7074", [(*a[1], b), (*a[2], b), t[1], t[0]])
        F.f("#6c7074", [(*a[0], b), (*a[1], b), t[0]])
        F.f("#6c7074", [(*a[2], b), (*a[3], b), t[1]])
        for z0, z1, k in ((3.86, 4.0, 0.85), (3.72, 3.86, 0.55)):
            q = canted(c, 1.4 * k, 0.92 * k, 0.62 * k)
            for p0, p1 in zip(q, q[1:]):
                F.f("#e4e1d6", [(*p0, z0), (*p1, z0), (*p1, z1), (*p0, z1)])
            F.f("#d4d0c4", [(x, y, z0) for x, y in q][::-1])
    F.pipe(W - 0.1, 0.2, E - 0.3)
    F.chimney("rc_brick_br", 0.4, 4.6, E - 0.4, E + 2.2, 0.7, 1.4, 4)


def balcony_house():      # yellow-brown stock brick with a long iron balcony full of plants, and a white side wall
    Y = 7.35
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR, W, E = part(L, 29.2, 34.4, Y), "sx_stock", 5.2, 9.7
    block(BR, F, 11.0, E, right="rc_render", cop="#b9b2a2")
    d, w1, w2 = Op(0.95, 1.0, 0.1, 2.95), Op(2.65, 1.05, 0.75, 2.05), Op(4.25, 1.05, 0.75, 2.05)
    xs = (1.45, 3.85)
    up = [Op(x, 1.1, 4.45, 2.35) for x in xs]
    hi = [Op(x, 1.0, 7.75, 1.25) for x in xs]
    F.wall(BR, 0, W, -0.6, E, [d, w1, w2] + up + hi)
    F.door(d, "#1a1b1d", 0.16, light=0.7)
    F.box("#b7b2a4", d.x0 - 0.1, d.x1 + 0.1, -0.4, 0.1, 0.25)
    for o in (w1, w2):
        light(F, o, "#1d1e20", (0.5,), 0, 0, 0.12, True, 0.72, "#1d1e20")
        F.frame(Op(o.cx, o.w + 0.2, o.z0 - 0.1, o.h + 0.2), "#1d1e20", 0.0, 0.1, 0.04)
    F.box("#2a2c2e", 1.72, 2.0, 1.7, 2.1, 0.03)
    for o in up:
        F.sash(o, nx=1, nz=1)
    for o in hi:
        F.sash(o, nx=1, nz=1)
    lintels(F, up + hi, "rc_brick_or", 0.28)
    z, h, out, x1 = 4.2, 1.0, 0.85, W + 0.35                      # the balcony, past the right corner
    F.box(IRON, -0.05, x1, z - 0.1, z, out, always=True)
    if K.FAR:
        F.box("#23272a", 0, x1, z + h * 0.3, z + h, out, -out + 0.05, "F", always=True)
    else:
        for zz in (z + 0.12, z + 0.72, z + h):
            F.box(IRON, 0, x1, zz - 0.02, zz + 0.02, out, -out + 0.03, "FTB")
        n = 18
        s = x1 / n
        for i in range(n + 1):
            F.box(IRON, i * s - 0.012, i * s + 0.012, z, z + h, out, -out + 0.02, "FL")
            if i < n:                                             # pointed arches between the uprights
                a, b, c = i * s, (i + 1) * s, (i + 0.5) * s
                for p0, p1 in (((a, z + 0.42), (c, z + 0.72)), ((b, z + 0.42), (c, z + 0.72))):
                    F.f(IRON, [(p0[0], -out - 0.004, p0[1]), (p1[0], -out - 0.004, p1[1]), (p1[0], -out - 0.004, p1[1] + 0.035), (p0[0], -out - 0.004, p0[1] + 0.035)][:: 1 if p0[0] < p1[0] else -1])
        for x in (0.0, x1):
            for zz in (z + 0.12, z + h):
                F.beam(IRON, (x, 0, zz), (x, -out, zz), 0.03)
        for x in (0.5, 2.6, 4.7):
            F.beam(IRON, (x, -0.02, z - 0.75), (x, -out * 0.85, z - 0.1), 0.05)
        for x in (0.3, 2.4, 2.8, 5.2):
            F.cyl(K.rng.choice(["#a4603f", "#8a8d8e", "#5a6a60"]), x, -out + 0.22, z, z + 0.3, 0.11, 0.15, 7)
    if not K.FAR:
        for x in (0.3, 2.4, 2.8, 5.2):                            # small plants only
            plants(F, x - 0.13, x + 0.13, z + 0.36, out - 0.22, 4, ("#4f7440", "#5f8a48", "#3f6236"), (0.06, 0.11), 0.03)
    F.chimney("rc_brick_br", W - 0.4, 4.2, 4.0, E + 2.0, 0.8, 1.2, 4)
    if not K.FAR:                                                 # the brown stack climbs the white side wall
        S = Frame(back(F, W, 0), back(F, W, 11), back(F, 1, 5), Y)
        c = S.loc(back(F, W, 4.2))[0]
        S.box("rc_brick_br", c - 0.7, c + 0.7, 4.0, E + 0.4, 0.25)


def low_restaurant():     # one storey behind a tall parapet, on the last stretch only
    Y = 7.3
    L = Frame(LEFT, RIGHT, (-1830.0, -40.0), Y)
    F, BR = part(L, 34.4, 40.8, Y), "rc_brick_br"
    W, H = F.W, 4.3
    ring = [back(F, 0, 0), RIGHT, (-1817.4, -20.6), (-1815.0, -22.2), (-1817.2, -25.5), (-1817.9, -26.6), (-1820.2, -25.2), back(L, 34.4, 24.2)]
    body(BR, ring, Y - 1.4, Y + H, skip=[(ring[0], ring[1])], cap="#55585a")
    CR, TR = "#e3d9ae", "#efe7c6"
    e = 4.85
    F.shopfront(0, e, 3.35, CR, TR, [("w", 1.0), ("w", 2.6), ("w", 1.0)], "GRILL ROOM", "#8c3a2a", fh=0.6, size=0.3, riser=0.6, trim=TR, back="#3a3630",
                goods=["#7a3428", "#c8a060", "#5a7a4a", "#d8d0c0"], mull=0)
    if not K.FAR:                                                 # a row of small top lights right across
        for i in range(1, 17):
            F.rect(TR, e * i / 17 - 0.018, e * i / 17 + 0.018, 2.05, 2.52, 0.045)
        for x in (4.92, W - 0.14):                                # two olive trees in pots either side of the door
            F.cyl("#3a3b3d", x, -0.34, -0.15, 0.4, 0.15, 0.2, 8)
            F.cyl("#6b5a48", x, -0.34, 0.4, 1.35, 0.03, n=5)
            for i in range(28):
                a = i * 2.4
                r = 0.08 + 0.2 * (i % 4) / 3
                F.blob(("#7f8f6a", "#94a27e", "#6c7d5a")[i % 3], x + r * math.cos(a), -0.36 + r * math.sin(a), 1.3 + 0.031 * i, 0.08 + 0.02 * (i % 2))
    F.f("#a5a8a8", [(-0.02, -0.62, 3.35), (e + 0.05, -0.62, 3.35), (e + 0.05, 0, 3.62), (-0.02, 0, 3.62)])
    F.box("#8a8d8e", -0.02, e + 0.05, 3.27, 3.35, 0.62, 0.0, "FLRB")
    d = Op(5.65, 0.95, 0.02, 2.35)
    F.wall(BR, e, W, -0.6, 3.62, [d])
    F.door(d, CR, 0.16, glazed=0.55)
    for s in (-1, 1):
        F.box(TR, d.cx + s * 0.58 - 0.1, d.cx + s * 0.58 + 0.1, -0.2, 2.45, 0.1)
    F.cornice(TR, d.cx - 0.7, d.cx + 0.7, 2.42, [(0.1, 0.22), (0.24, 0.12)])
    F.wall(BR, 0, W, 3.62, 4.2)
    F.wall("rc_render", 0, W, 4.2, 5.2)
    F.box("#d8d3c4", 0, W, 4.14, 4.24, 0.06)
    F.cornice("#cfc8b4", 0, W, 5.2, [(0.16, 0.1), (0.28, 0.13)], ret=False)
    F.dentils("#cfc8b4", 0, W, 5.1, 0.13, 0.11, 0.12, 0.3)
    F.wall(BR, 0, W, 5.4, 6.35)
    F.box("#e4e1d8", 0, W, 6.35, 6.47, 0.06, 0.4, "FKLRTB", always=True)
    F.box(BR, 0, W, H - 0.2, 6.35, 0.0, 0.35, "KLR", always=True)
    F.lantern(e + 0.05, 2.75, 0.45, 0.8)
    F.lantern(W - 0.15, 2.75, 0.45, 0.8)
    for i, x in enumerate((0.6, 1.5, 3.4, 4.3)):                   # boxes on legs, overflowing with flowers, by the wall
        F.box("#2b2c2f", x - 0.42, x + 0.42, 0.12, 0.68, 0.62, -0.2, "FKLRT")
        for s in (-0.33, 0.33):
            F.box("#2b2c2f", x + s - 0.03, x + s + 0.03, -0.2, 0.3, 0.6, -0.54, "FKLR")
        plants(F, x - 0.38, x + 0.38, 0.74, 0.42, 11, ("#c8455a", "#e8e2d8", "#b05aa0", "#4f7a3a", "#5d8a42", "#e0b040"), (0.07, 0.13), 0.12)


# ------------------------------------------------------------------------------ castle side, No. 36 to the painted arches

def no36b():              # four floors, five bays, brown-red brick, white splayed heads, an iron crest right across
    Y = 7.85
    R = [(-1883.4, -45.0), (-1884.5, -46.2), (-1874.3, -52.9), (-1869.7, -43.7), (-1868.9, -42.4), (-1877.7, -37.3), (-1878.5, -38.6),
         (-1880.5, -42.2), (-1881.5, -41.6)]
    BR, BL = "sx_red36", "#1a2a50"
    F = Frame(R[2], R[4], R[0], Y)
    W, E = F.W, 12.3
    body(BR, R, Y - 1.2, Y + E, skip=[(R[2], R[3]), (R[3], R[4]), (R[4], R[5])], cap="#4a4d50")
    d = Op(1.45, 1.35, 0.1, 2.75)
    F.wall(BL, 0, 2.9, -0.6, 4.15, [d], t=0.45)
    F.door(d, "#17284f", 0.45, light=0.55)
    for e in (-1, 1):
        x = d.cx + e * 1.02
        F.box(BL, x - 0.32, x + 0.32, -0.4, 3.0, 0.2)
        for r0, r1 in ((0.25, 1.0), (1.2, 2.0), (2.15, 2.85)):
            F.box("#22386a", x - 0.2, x + 0.2, r0, r1, 0.24, -0.2, "FLRT")
        for s in (-0.17, 0.17):                                   # brackets in pairs
            scroll_console(F, x + s, 3.0, 3.75, "#22386a", 0.24, 0.42)
    F.box(BL, d.cx - 0.75, d.cx + 0.75, 2.95, 3.75, 0.24)

    F.cornice(BL, 0, 2.9, 3.75, [(0.5, 0.14), (0.6, 0.14), (0.7, 0.12)])
    F.box("#b7b2a4", d.x0 - 0.1, d.x1 + 0.1, -0.3, 0.1, 0.25)
    F.shopfront(2.9, W, 4.15, "#e9e8e4", "#f0efea", [("w", 2.9), ("d", 1.05), ("w", 2.9)], "SWEETS & ICES", "#b0468a", fh=0.55, size=0.34,
                trim="#dcdad2", back="#efe6e4", goods=["#e07aa8", "#f0c0d4", "#7ac0c8", "#f2e6a0", "#c85a8a", "#ffffff"], lights=0, mull=1)
    F.hanging(3.5, 3.95, 0.35, 0.8, 0.6, "#f2eff0", "SWEETS", "#b0468a", 0.16, "#d8d4d6", scroll=False)
    xs = [1.25 + i * (W - 2.5) / 4 for i in range(5)]
    ops, blind = [], []
    for z, h, w, nz in ((5.05, 2.0, 1.15, 3), (8.0, 1.6, 1.1, 3), (10.45, 0.85, 1.1, 1)):
        for i, x in enumerate(xs):
            (blind if i == 2 else ops).append((Op(x, w, z, h), nz))
    F.wall(BR, 0, W, 4.15, E, [o for o, _ in ops + ([] if K.FAR else blind)])
    for o, nz in ops:
        F.sash(o, nx=1, nz=nz, sill="#e9e7e0")
    if not K.FAR:                                                  # the middle bay is bricked up on every floor, sills and heads kept
        for o, _ in blind:
            F.pane(BR, o, 0.1)
            F.box("#e9e7e0", o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.09, 0.1)
    lintels(F, [o for o, _ in ops + blind])
    F.box("#efede6", 0, W, E - 0.38, E - 0.24, 0.12, always=True)
    F.box("#8f8a80", 0, W, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)
    if not K.FAR:                                                  # the cast-iron crest: a rail of scrolls over the whole ground floor
        F.box(IRON, 0, W, 4.16, 4.2, 0.4, -0.36, "FT")
        F.box(IRON, 0, W, 4.62, 4.65, 0.4, -0.37, "FT")
        n = 26
        for i in range(n):
            x, s = W * (i + 0.5) / n, W / n
            F.disc(IRON, x, 4.4, s * 0.3, 0.15, 0.4, 8, 0.02)
            F.f(IRON, [(x - s * 0.42, -0.39, 4.65), (x - s * 0.3, -0.39, 4.65), (x + 0.02, -0.39, 4.92), (x - 0.02, -0.39, 4.92)])
            F.f(IRON, [(x + s * 0.3, -0.39, 4.65), (x + s * 0.42, -0.39, 4.65), (x + 0.02, -0.39, 4.92), (x - 0.02, -0.39, 4.92)])
    F.pipe(W - 0.12, 4.3, E - 0.4)
    # the big party wall over the one-storey shop: white behind, ochre at the front, brick at the very top
    S = Frame(R[4], R[5], R[2], Y)
    D = S.W
    S.wall("rc_render", 0, D, -1.2, E)
    och = [(D - 5.4, 0.0), (D, 0.0), (D, 10.7), (D - 0.35, 10.7), (D - 1.1, 9.2), (D - 1.9, 7.9), (D - 1.75, 7.1), (D - 2.9, 6.0), (D - 3.4, 4.9), (D - 5.0, 4.1)]
    S.f("rc_ochre", [(x, -0.02, z) for x, z in och])
    S.f("rc_brick_br", [(x, -0.03, z) for x, z in ((D - 0.35, 10.7), (D, 10.7), (D, E), (D - 5.6, E), (D - 5.2, 11.75), (D - 2.2, 11.6), (D - 1.2, 10.9))])
    if not K.FAR:
        for p0, p1 in (((D - 1.9, 7.9), (D - 0.35, 10.7)), ((D - 3.4, 4.9), (D - 1.75, 7.1))):       # the old roof line's edge
            S.beam("#b8a98a", (p0[0], -0.03, p0[1]), (p1[0], -0.03, p1[1]), 0.1, 0.05)
    S.box("#8f8a80", 0, D, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)


def florist2():           # one storey, flat roofed: black door, then three windows hung with flowers
    Y = 7.7
    R = [(-1866.9, -38.2), (-1866.5, -38.7), (-1868.9, -42.4), (-1877.7, -37.3), (-1879.6, -36.3), (-1882.1, -34.8), (-1879.2, -29.6),
         (-1877.5, -30.5), (-1870.5, -34.5), (-1871.2, -35.6)]
    F = Frame(R[1], R[2], R[4], Y)
    body("rc_brick_br", R, Y - 1.2, Y + 3.75, skip=[(R[1], R[2])], cap="#4a4d50")
    W = F.W
    F.shopfront(0, W, 3.75, "#17181a", "#1f1d1d", [("d", 0.95), ("w", 0.9), ("w", 0.9), ("w", 0.9)], "FLORIST", "#e9e4da", fh=0.7, size=0.4, back="#d8c0c4", lights=0,
                goods=["#e8a0b4", "#d86a8c", "#f2dce0", "#7a9a5c", "#b48ac8", "#f0ece4"], trim="#222426", dcol="#1c1d20")
    F.box("#8d9092", -0.02, W + 0.02, 3.75, 3.83, 0.36, 0.3)
    if not K.FAR:
        r = K.rng
        cols = ("#e8b8cc", "#b9a0d8", "#efe6ee", "#d88ab0", "#8a78c0", "#5d8248", "#4f7440")
        for i in range(84):
            F.blob(r.choice(cols), 0.15 + (W - 0.3) * i / 83, -0.2 - r.uniform(0, 0.14), 2.76 + r.uniform(-0.15, 0.09), r.uniform(0.05, 0.11))
        for i in range(26):
            F.blob(r.choice(cols), W - 0.13 + r.uniform(-0.07, 0.07), -0.15, 0.8 + i * 0.075, r.uniform(0.05, 0.1))
        for i in range(9):
            for k in range(3):
                F.blob("#a896d4" if i % 3 else "#e6d6ea", 0.4 + i * (W - 0.8) / 8, -0.17, 2.66 - k * 0.12, 0.075 - k * 0.018)


def bank2():              # carved stone below; brick with one canted stone oriel between pairs of round-headed windows
    Y = 7.65
    R = [(-1885.6, -26.1), (-1879.2, -29.6), (-1877.5, -30.5), (-1870.5, -34.5), (-1871.2, -35.6), (-1866.9, -38.2), (-1862.5, -30.7),
         (-1872.0, -24.6), (-1871.3, -23.4), (-1882.4, -17.0), (-1885.1, -15.6), (-1886.8, -19.2), (-1883.1, -21.4)]
    ST, SM, SD, RB = "sx_bank", "#e8caa2", "#c4a276", "sx_orange2"
    F = Frame(R[5], R[6], R[0], Y)
    W, E = F.W, 10.9
    fr = [R[5], R[6], R[7], (-1870.5, -34.5), R[4]]
    body(RB, fr, Y - 1.2, Y + E, skip=[(R[5], R[6])], edges={(R[4], R[5]): "rc_ochre", (R[3], R[4]): "rc_ochre", (R[6], R[7]): "rc_brick_br"}, cap="#4a4d50")
    body("rc_brick_br", [R[0], R[1], R[2], R[3], R[7], R[8], R[9], R[10], R[11], R[12]], Y - 1.4, Y + 6.2, cap="#4a4d50")
    PS = "rc_pale"
    LS = "#e8ccaa"
    # ground floor, left to right: door, window, window, double door
    dl, w1, w2, dr = Op(1.0, 1.05, 0.02, 3.2), Op(3.15, 1.4, 1.1, 2.12), Op(5.5, 1.4, 1.1, 2.12), Op(W - 1.05, 1.25, 0.02, 3.2)
    F.wall(LS, 0, W, -0.6, 4.6, [dl, w1, w2, dr], t=0.3)
    F.door(dl, "#17181a", 0.3, glazed=0.5, light=0.85)
    F.door(dr, "#17181a", 0.3, glazed=0.6, light=0.85, leaves=2)
    for o in (w1, w2):
        light(F, o, "#17181a", (), 0, 0, 0.26, True, 0.72)
        F.box(LS, o.x0 - 0.2, o.x1 + 0.2, 0.86, 1.02, 0.16)
        for s in (-0.36, 0.36):
            F.box("#bfab84", o.cx + s - 0.3, o.cx + s + 0.3, 0.12, 0.72, 0.05)
    for x in (0.24, 2.02, 4.32, 6.6, W - 0.24):
        F.box(LS, x - 0.24, x + 0.24, -0.5, 1.02, 0.2)
        F.box(LS, x - 0.2, x + 0.2, 1.02, 3.0, 0.13)
        F.box("#bfab84", x - 0.11, x + 0.11, 1.2, 2.85, 0.15)
        if not K.FAR:                                              # carved leafy capitals
            for i in range(3):
                F.blob(LS, x + (i - 1) * 0.15, -0.19, 3.12, 0.12)
                F.blob(LS, x + (i - 1) * 0.17, -0.21, 3.3, 0.11)
        F.box(LS, x - 0.28, x + 0.28, 3.4, 3.52, 0.28)
    F.cornice(LS, 0, W, 3.7, [(0.14, 0.4), (0.24, 0.12), (0.4, 0.16), (0.3, 0.12)], ret=False)
    for x in (0.24, 2.02, 4.32, 6.6, W - 0.24):
        F.box(LS, x - 0.26, x + 0.26, 3.52, 4.15, 0.26)
    if not K.FAR:                                                  # garland round the right-hand door
        cols = ("#e8b8cc", "#b9a0d8", "#efe6ee", "#d88ab0", "#8a78c0", "#5d8248", "#4f7440")
        for i in range(56):
            t = i / 55 * 3
            x, z = (dr.x0, 0.9 + 2.3 * t) if t < 1 else ((dr.x0 + dr.w * (t - 1), 3.2) if t < 2 else (dr.x1, 3.2 - 2.3 * (t - 2)))
            F.blob(K.rng.choice(cols), x + K.rng.uniform(-0.08, 0.08), -0.06, z + K.rng.uniform(-0.08, 0.08), K.rng.uniform(0.07, 0.13))
    F.lantern(2.02, 2.55, 0.45, 0.85)
    F.lantern(6.6, 2.55, 0.45, 0.85)
    # first floor
    pair = [Op(c + s * 0.44, 0.62, 5.65, 1.35, "round") for c in (1.45, W - 1.45) for s in (-1, 1)]
    low = [Op(c + s * 0.42, 0.56, 9.05, 0.42, "round") for c in (1.45, W / 2, W - 1.45) for s in (-1, 1)]
    F.wall(RB, 0, W, 4.6, E, pair + low, t=0.2, reveal=SM)
    for o in pair + low:
        F.pane(("rc_glass", "#ffb868" if o.cx < 3 else "#000000"), o, 0.2) if not K.FAR else None
        F.frame(o, "#26221f", 0.2, 0.06, 0.05)
        F.arch_band(SM, o, 0.13, 0.09, foot=False)
    if not K.FAR:
        for o in pair:
            F.box("#26221f", o.x0, o.x1, 6.3, 6.38, -0.13, 0.2, "FTB")
        for c in (1.45, W - 1.45):
            for x in (c - 0.88, c, c + 0.88):                      # little columns
                F.cyl(SM, x, -0.07, 5.65, 6.85, 0.075, 0.07, 8, cap=False)
                F.box(SM, x - 0.13, x + 0.13, 6.85, 7.02, 0.16)
                F.box(SM, x - 0.12, x + 0.12, 5.5, 5.65, 0.16)
    for c in (1.45, W - 1.45):
        F.box(SM, c - 1.1, c + 1.1, 5.35, 5.5, 0.22)
        for s in (-0.8, 0.8):
            F.box(SM, c + s - 0.12, c + s + 0.12, 5.05, 5.35, 0.18)
        F.box(ST, c - 0.95, c + 0.95, 7.62, 8.1, 0.06)              # carved panel over
        F.box(SM, c - 1.1, c + 1.1, 8.1, 8.22, 0.14)
    F.quoins(SM, 0, 4.7, E - 0.6, 1, 0.05, 0.42, 0.27, 0.34)
    F.quoins(SM, W, 4.7, E - 0.6, -1, 0.05, 0.42, 0.27, 0.34)
    for z in (8.55, 8.85):
        F.box(SM, 0, W, z, z + 0.1, 0.09)
    F.box(SM, 0, W, 9.95, 10.08, 0.1)
    # the one oriel, on a carved bracket, with a flat stone roof
    c, p = W / 2, canted(W / 2, 1.5, 0.92, 0.85)
    bay(F, p, 5.2, 8.0, [(5.75, 1.9)], ST, "#26221f", 0, 1, SM, 0.2, lead=SM, lit=True)
    if not K.FAR:                                                  # the wide middle light is two sashes under a transom
        F.box("#26221f", c - 0.05, c + 0.05, 5.75, 7.65, 0.85, -0.76, "FLR")
        F.box("#26221f", c - 0.72, c + 0.72, 6.98, 7.06, 0.84, -0.77, "FTB")
    if not K.FAR:
        for z0, z1, k in ((4.98, 5.2, 0.86), (4.78, 4.98, 0.62)):
            q = canted(c, 1.5 * k, 0.92 * k, 0.85 * k)
            for p0, p1 in zip(q, q[1:]):
                F.f(SM if k > 0.7 else SD, [(*p0, z0), (*p1, z0), (*p1, z1), (*p0, z1)])
            F.f(SD, [(x, y, z0) for x, y in q][::-1])
        F.box(SM, c - 0.2, c + 0.2, 4.15, 5.0, 0.6)
        F.disc(SM, c, 4.72, 0.17, 0.2, 0.68, 10, 0.08)
        q = canted(c, 1.62, 1.0, 0.98)
        for p0, p1 in zip(q, q[1:]):
            F.f(SM, [(*p0, 8.0), (*p1, 8.0), (*p1, 8.22), (*p0, 8.22)])
        F.f(SM, [(x, y, 8.22) for x, y in q])
        F.f(SM, [(x, y, 8.0) for x, y in q][::-1])
    # parapet with small pediments
    F.dentils(SM, 0, W, E - 0.42, 0.26, 0.14, 0.12, 0.3)
    F.cornice(SM, 0, W, E - 0.28, [(0.3, 0.12), (0.42, 0.14)], ret=False)
    F.box(SM, 0, W, E - 0.02, E + 0.5, 0.1, 0.24, "FKLRT", always=True)
    for x, hw in ((1.45, 0.55), (c, 0.8), (W - 1.45, 0.55)):
        F.f(SM, [(x - hw, -0.16, E + 0.5), (x + hw, -0.16, E + 0.5), (x, -0.16, E + 0.5 + hw * 0.6)])
        F.f(SD, [(x + hw, -0.16, E + 0.5), (x + hw, 0.2, E + 0.5), (x, 0.2, E + 0.5 + hw * 0.6), (x, -0.16, E + 0.5 + hw * 0.6)])
        F.f(SD, [(x, -0.16, E + 0.5 + hw * 0.6), (x, 0.2, E + 0.5 + hw * 0.6), (x - hw, 0.2, E + 0.5), (x - hw, -0.16, E + 0.5)])
    F.pipe(W - 0.06, 0.3, E - 0.5)


def arches2():            # pale painted arches; a long white carved drape and three bowed balconies over
    Y = 7.6
    R = [(-1862.5, -30.7), (-1861.9, -31.0), (-1858.0, -24.3), (-1868.0, -18.0), (-1872.9, -15.1), (-1874.4, -16.9), (-1880.3, -13.3),
         (-1882.4, -17.0), (-1871.3, -23.4), (-1872.0, -24.6)]
    P, BR = "rc_pale", "rc_brick_rb"
    F = Frame(R[1], R[2], R[7], Y)
    W, E = F.W, 10.8
    body(BR, [R[0], R[1], R[2], R[3], R[8], R[9]], Y - 1.2, Y + E, skip=[(R[1], R[2])], cap="#4a4d50")
    body(BR, [R[3], R[4], R[5], R[6], R[7], R[8]], Y - 1.4, Y + 5.6, cap="#4a4d50")
    w1, d, w2 = Op(1.35, 1.5, 1.1, 1.55, "round"), Op(W / 2, 1.5, 0.22, 2.43, "round"), Op(W - 1.35, 1.5, 1.1, 1.55, "round")
    F.wall(P, 0, W, -0.6, 4.3, [w1, d, w2], t=0.3)
    for o in (w1, w2):
        F.sash(o, WHITE, 3, 4, None, t=0.3, lit=True)
        F.arch_band("#e8e9ee", o, 0.2, 0.07, foot=False)
        F.box("#e8e9ee", o.x0 - 0.3, o.x0, 2.5, 2.65, 0.09)
        F.box("#e8e9ee", o.x1, o.x1 + 0.3, 2.5, 2.65, 0.09)
        F.box("#3c4248", o.x0 - 0.18, o.x1 + 0.18, 0.95, 1.1, 0.16)
        F.box("#3a3e42", o.x0, o.x1, 0.12, 0.62, 0.03)
        if not K.FAR:
            for i in range(1, 9):
                F.rect("#6a6f74", o.x0 + o.w * i / 9 - 0.015, o.x0 + o.w * i / 9 + 0.015, 0.15, 0.6, -0.035)
    F.arch_band("#e8e9ee", d, 0.2, 0.09)
    F.arch_band("#d5d7de", d, 0.08, 0.14)
    F.door(d, "#4a2416", 0.3, leaves=1, handle="#8a8378")
    if not K.FAR:
        for i in range(1, 8):
            a = math.pi * i / 8
            r = d.w / 2 - 0.04
            F.beam(IRON, (d.cx + 0.25 * math.cos(a), 0.27, d.z1 + 0.05 + 0.25 * math.sin(a)), (d.cx + r * math.cos(a), 0.27, d.z1 + 0.05 + r * math.sin(a) * 0.95), 0.025)
        for r in (0.26, 0.5, 0.68):
            p = [(d.cx + r * math.cos(math.pi * i / 12), 0.255, d.z1 + 0.05 + r * math.sin(math.pi * i / 12)) for i in range(13)]
            for a, b in zip(p, p[1:]):
                F.beam(GOLD, a, b, 0.045)
        for i in range(7):
            a = math.pi * (i + 0.5) / 7
            F.disc(GOLD, d.cx + 0.58 * math.cos(a), d.z1 + 0.05 + 0.58 * math.sin(a), 0.06, 0.06, -0.24, 6, 0.02)
    F.box("#4c4e50", d.x0 - 0.35, d.x1 + 0.35, -0.4, 0.2, 0.3)
    F.box("#4c4e50", 0, W, -0.6, 0.12, 0.05)
    F.box("#e2e3e8", 0, W, 4.1, 4.3, 0.1)
    F.box("#f0eee6", w1.x1 + 0.14, w1.x1 + 0.5, 1.4, 2.35, 0.05)
    F.box("#f0eee6", w2.x0 - 0.5, w2.x0 - 0.14, 1.4, 2.35, 0.05)
    F.text("GALLERY", w1.x1 + 0.32, 2.2, 0.06, 0.09, "#3a3a3a", 0.34)
    xs = (1.35, W / 2, W - 1.35)
    ops = sashes(F, BR, 0, W, 4.3, E, [(4.55, 2.3, xs, 1.1, 1, 3), (8.05, 1.45, xs, 1.05, 1, 3)], head=None)
    if not K.FAR:
        for o in ops:
            F.rect("rc_brick_red", o.x0 - 0.1, o.x1 + 0.1, o.z1, o.z1 + 0.24, -0.012)
    for x in xs:
        bow_rail(F, x, 0.88, 0.55, 4.52, 0.85)
    # the drape: three deep loops hung from four points, a tail of leaves at each
    SW = "#eeebe2"
    pts = [0.25] + [(xs[i] + xs[i + 1]) / 2 for i in range(2)] + [W - 0.25]
    if K.FAR:
        for a, b in zip(pts, pts[1:]):
            F.box(SW, a, b, 7.42, 7.55, 0.05, always=True)
    else:
        for a, b in zip(pts, pts[1:]):
            n = 9
            q = [(a + (b - a) * i / n, 7.78 - 0.34 * math.sin(math.pi * i / n)) for i in range(n + 1)]
            for i, (p0, p1) in enumerate(zip(q, q[1:])):
                t = 0.13 + 0.1 * math.sin(math.pi * (i + 0.5) / n)
                F.beam(SW, (p0[0], -0.06, p0[1]), (p1[0] + 0.02, -0.06, p1[1]), t, 0.12)
        for x in pts:
            F.blob(SW, x, -0.08, 7.84, 0.17)
            for i in range(7):
                F.blob(SW, x + (0.05 if i % 2 else -0.05), -0.06, 7.62 - i * 0.16, 0.12 - i * 0.008)
    F.cornice("#e9e1c8", 0, W, E - 0.75, [(0.12, 0.12), (0.26, 0.12), (0.42, 0.14)], ret=False)
    F.box("#8f8a80", 0, W, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)
    F.pipe(0.15, 0.2, E - 0.9)
    F.chimney(BR, 0.7, 4.5, E - 0.4, E + 2.2, 0.8, 1.6, 4)


# ------------------------------------------------------------------------------ the weatherboards and the orange house

def cider_house2():       # a tall weatherboarded gable to the street over a navy shop with a bowed window
    Y = 7.5
    R = [(-1854.3, -19.2), (-1864.8, -12.2), (-1865.9, -11.6), (-1868.1, -15.6), (-1856.5, -23.1), (-1856.1, -23.4), (-1854.0, -19.4)]
    F = Frame(R[5], R[6], R[2], Y)
    W = F.W
    CB, TR, BL = "sx_taupe", "#cbbfb7", "#22365e"
    J, z1, E, RISE = 0.5, 3.2, 8.35, 3.3
    body("rc_brick_br", R, Y - 1.2, Y + z1, skip=[(R[5], R[6])], edges={(R[4], R[3]): "rc_cream", (R[4], R[5]): "rc_cream"})
    up = quad(F, [back(F, 0, -J), back(F, W, -J), (-1865.9, -11.6), (-1868.1, -15.6)])
    body(CB, up, Y + z1, Y + E, skip=[(up[0], up[1])])
    roof("rc_tile", None, up, Y + E, RISE, "y", 0.28, rear=CB)
    F.f("#1b2a4a", [(0, -J, z1), (0, 0, z1), (W, 0, z1), (W, -J, z1)][::-1])
    # shop: recessed entrance on the left, a wide bow to the right that curves round toward the alley
    lob = Op(0.85, 1.1, 0.02, 2.55)
    F.wall(BL, 0, W, -0.6, z1, [lob], t=0.9)
    F.door(lob, "#1c2d50", 0.9, glazed=0.6, light=0.35)
    F.f("#8a7a64", [(lob.x0, -0.1, 0.03), (lob.x1, -0.1, 0.03), (lob.x1, 0.9, 0.03), (lob.x0, 0.9, 0.03)])
    c, half, out = W - 1.32, 1.28, 0.42
    b = bow(c, half, out, 6)
    if K.FAR:
        F.box(BL, c - half, c + half, -0.5, 2.7, out * 0.8, always=True)
        F.rect(("rc_glass", "#000000"), c - half + 0.1, c + half - 0.1, 0.75, 2.6, -out * 0.8 - 0.03)
    else:
        F.rect(("rc_inside", "#5a4630"), c - half, c + half, 0.7, 2.65, -0.005)
        for i in range(9):                                         # what stands in it
            x = c - 1.0 + i * 0.25
            F.box(("rc_inside", K.rng.choice(["#8a5a2c", "#c08a3c", "#5a3a22", "#3a5a3a", "#d8b060"])), x - 0.08, x + 0.08, 0.72, K.rng.uniform(0.95, 1.5), 0.12)
        for p, q in zip(b, b[1:]):
            B = Frame(back(F, *p), back(F, *q), back(F, c, 4), Y)
            w = B.W
            B.box(BL, 0, w, -0.5, 0.7, 0.0)
            B.box("#2c4576", 0.08, w - 0.08, 0.05, 0.55, 0.03)
            B.box("#2c4576", 0, w, 0.7, 0.78, 0.06)
            o = Op(w / 2, w, 0.78, 1.87)
            B.pane("rc_clear", o, 0.0)
            B.frame(o, "#2c4576", 0.0, 0.035, 0.04)
            B.box("#2c4576", 0, w, 2.13, 2.19, 0.04)
            for k, col in enumerate(("#8f3a34", "#c9a24c", "#3f6a58")):
                B.rect(col, w * k / 3 + 0.03, w * (k + 1) / 3 - 0.02, 2.24, 2.55, -0.01)
            B.box(BL, 0, w, 2.65, 2.78, 0.06)
        F.f(BL, [(x, y, 2.78) for x, y in b])
    U = Frame(up[0], up[1], up[2], Y)
    xs = (W * 0.29, W * 0.72)
    ops = [Op(x, 0.95, z, h) for z, h in ((4.5, 1.5), (6.65, 1.35)) for x in xs]
    U.wall(CB, 0, W, z1, E, ops, t=0.08)
    U.f(CB, [(0, 0, E), (W, 0, E), (W / 2, 0, E + RISE)])
    for o in ops:
        U.sash(o, "#f0ebe0", 1, 3, "#f0ebe0", t=0.08)
        U.box("#efe8d8", o.x0 - 0.16, o.x1 + 0.16, o.z1 + 0.04, o.z1 + 0.14, 0.24)
    if not K.FAR:
        a = Op(W / 2, 1.05, E + 0.95, 0.55)                        # small wide attic light
        U.rect(("rc_glass", "#ffb868"), a.x0, a.x1, a.z0, a.z1, -0.02)
        U.frame(a, "#f0ebe0", -0.02, 0.07, 0.05)
        U.bars(a, "#f0ebe0", -0.02, 3, 0)
    U.box(BL, 0, W, z1, z1 + 0.66, 0.1, always=True)
    U.text("CIDER HOUSE", W / 2, z1 + 0.34, 0.12, 0.3, "#e9e2cc", W * 0.72)
    U.box("#2c4576", -0.04, W + 0.04, z1 + 0.66, z1 + 0.78, 0.24)
    for x in (0.0, W):
        U.box(TR, x - 0.07, x + 0.07, z1, E, 0.04, 0.07)
    for s in (-1, 1):
        U.beam(TR, (W / 2 + s * (W / 2 + 0.27), -0.27, E - 0.36), (W / 2, -0.27, E + RISE + 0.02), 0.2, 0.05, always=True)
    F.chimney("rc_brick_br", W / 2, 9.0, E + 1.0, E + RISE + 1.3, 1.2, 0.8, 4)


def gift_shop2():         # one broad uneven gable to the street, a single wide casement, a grey-green shop
    Y = 7.42
    R = [(-1851.9, -14.8), (-1862.8, -8.2), (-1864.8, -12.2), (-1854.3, -19.2), (-1854.0, -19.4), (-1853.6, -19.7), (-1851.1, -15.3)]
    F = Frame(R[5], R[6], R[1], Y)
    W = F.W
    WB, GG, sL, sR = "sx_taupe", "#66756e", 0.5, 0.62
    J, z1, zl, zr, zt, t = 0.4, 2.95, 5.75, 4.75, 8.35, 0.42
    body("rc_brick_br", R, Y - 1.2, Y + z1, skip=[(R[5], R[6])])
    q = quad(F, [back(F, 0, -J), back(F, W, -J), R[1], R[2]])
    A, B, C, D = q
    P = lambda p, h: K.wpt(p[0], p[1], Y + h)
    mix = lambda p, r, k: (p[0] + (r[0] - p[0]) * k, p[1] + (r[1] - p[1]) * k)
    fa, ba = mix(A, B, t), mix(D, C, t)
    K.face(WB, [P(D, z1), P(A, z1), P(A, zl), P(D, zl)])
    K.face(WB, [P(B, z1), P(C, z1), P(C, zr), P(B, zr)])
    dL, cR = mix(D, C, sL / W), mix(D, C, 1 - sR / W)
    K.face(WB, [P(C, z1), P(D, z1), P(D, zr), P(C, zr)])
    K.face(WB, [P(dL, zr), P(D, zr), P(D, zl), P(dL, zl)])
    K.face(WB, [P(cR, zr), P(dL, zr), P(dL, zl), P(ba, zt)])
    U = Frame(A, B, C, Y)
    ov = 0.3
    dep = F.loc(ba)[1] + J                                          # a short level shoulder at each end, then the two unequal slopes
    line = [(-ov, zl + 0.0), (sL, zl + 0.05), (W * t, zt), (W - sR, zr + 0.05), (W + ov, zr)]
    for p0, p1 in zip(line, line[1:]):
        f = [(p0[0], -ov, p0[1]), (p1[0], -ov, p1[1]), (p1[0], dep, p1[1]), (p0[0], dep, p0[1])]
        U.f("rc_tile", f)
        U.f("#4a443c", [(x, y, z - 0.03) for x, y, z in f][::-1])
    o = Op(W * 0.47, 2.05, 4.45, 1.2)
    U.wall(WB, 0, W, z1, 4.6, [Op(o.cx, o.w, 4.45, 0.15)] if False else (), t=0.08)
    U.f(WB, [(0, 0, 4.6), (W, 0, 4.6), (W, 0, zr), (0, 0, zr)])
    U.f(WB, [(0, 0, zr), (sL, 0, zr), (sL, 0, zl), (0, 0, zl)])
    U.f(WB, [(sL, 0, zr), (W - sR, 0, zr), (W * t, 0, zt), (sL, 0, zl)])
    if K.FAR:
        U.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.03)
    else:                                                          # three small-paned casements under a thin dark hood
        U.rect(("rc_glass", "#ffb868"), o.x0, o.x1, o.z0, o.z1, -0.03)
        U.frame(o, "#f2efe8", -0.03, 0.08, 0.06)
        for k in (1, 2):
            U.box("#f2efe8", o.x0 + o.w * k / 3 - 0.05, o.x0 + o.w * k / 3 + 0.05, o.z0, o.z1, 0.09)
        U.bars(o, "#f2efe8", -0.03, 8, 2, 0.028, 0.02)
        U.box("#4a4640", o.x0 - 0.15, o.x1 + 0.15, o.z1 + 0.06, o.z1 + 0.13, 0.26)
        U.box("#f2efe8", o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.12)
    F.f("#55625c", [(0, -J, z1), (0, 0, z1), (W, 0, z1), (W, -J, z1)][::-1])
    F.shopfront(0, W, z1, GG, GG, [("w", 1.35), ("d", 0.9), ("w", 2.0)], "", trim="#76867e", fh=0.2, back="#e0c8a0", mull=1, lights=1)
    U.box(GG, 0, W, z1, z1 + 0.68, 0.1, always=True)
    U.text("GIFTS & CARDS", W / 2, z1 + 0.35, 0.12, 0.28, "#e9e4d4", W * 0.75)
    U.box("#76867e", -0.04, W + 0.04, z1 + 0.68, z1 + 0.78, 0.22)
    for p0, p1 in zip(line, line[1:]):
        U.beam("#a5968d", (p0[0], -ov + 0.02, p0[1] - 0.06), (p1[0], -ov + 0.02, p1[1] - 0.06), 0.13, 0.05, always=True)
    F.beam("#5a4632", (0.12, -0.05, 2.1), (0.12, -J, 2.9), 0.1)     # wooden corner bracket
    F.chimney("rc_brick_br", W * 0.2, 7.0, 6.2, zt + 1.5, 1.0, 0.8, 4)
    for x in (0.35, W - 0.35):                                      # clipped trees in black square pots, against the front
        F.box(IRON, x - 0.2, x + 0.2, -0.2, 0.42, 0.5, -0.12, "FKLRT")
        F.cyl("#5a4632", x, -0.31, 0.42, 1.0, 0.03, n=5)
        for z, r in ((1.12, 0.26), (1.42, 0.2)):
            F.blob("#3f6236", x, -0.31, z, r)


def orange_house():       # stock brick over lilac arches over a red brick band over bright orange piers
    Y = 7.4
    R = [(-1851.9, -14.8), (-1850.0, -11.3), (-1849.8, -11.0), (-1860.0, -3.5), (-1862.8, -8.2)]
    F = Frame(R[0], R[2], R[4], Y)
    W, E = F.W, 9.9
    LI, OR, RB, ST, GN = "#b1b0b5", "#d9641f", "sx_orange", "#dcd4c4", "#1f3d33"
    YB = "sx_gold"
    body(YB, R, Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2]), (R[2], R[3])], cap="#4a4d50")
    dl, w, dr = Op(0.72, 0.8, 0.05, 2.35), Op(W / 2, 1.3, 0.6, 1.75), Op(W - 0.72, 0.8, 0.05, 2.35)
    F.wall(OR, 0, W, -0.6, 2.75, [dl, w, dr], t=0.22)
    for o in (dl, dr):
        F.door(o, GN, 0.22, glazed=0.0, light=0.5)
    if not K.FAR:
        F.display(w, 0.22, "#4a3426", ["#c2542a", "#d8a040", "#3a5a4a"], 0.5)
        F.frame(w, "#23201d", 0.22, 0.08, 0.08)
        F.box(OR, w.x0 - 0.1, w.x1 + 0.1, 0.48, 0.6, 0.1)
        for x in (0.16, 1.32, W - 1.32, W - 0.16):
            F.box(OR, x - 0.15, x + 0.15, -0.5, 2.62, 0.06)
            F.box("#e6e0d2", x - 0.18, x + 0.18, 2.62, 2.76, 0.1)
    # the band of bare brick with a wide flat arch and white keystone
    F.wall(RB, 0, W, 2.75, 3.95)
    if not K.FAR:
        s = Op(W / 2, 2.0, 2.78, 0.02, "seg", 0.6)
        F.f("#a8482a", [(s.x0, -0.015, 2.8), (s.x1, -0.015, 2.8)] + [(x, -0.015, z) for x, z in s.curve()])
        F.arch_band("#d4693c", s, 0.42, 0.06, foot=False)
        F.f(ST, [(W / 2 - 0.13, -0.1, 3.3), (W / 2 + 0.13, -0.1, 3.3), (W / 2 + 0.21, -0.1, 3.94), (W / 2 - 0.21, -0.1, 3.94)])
        F.box("#2c3b38", W / 2 - 0.88, W / 2 + 0.88, 2.78, 2.97, 0.08)
        F.text("NOODLES & TEA", W / 2, 2.87, 0.09, 0.12, "#e8e6dc", 1.5)
    F.box(ST, 0, W, 3.95, 4.1, 0.13, always=True)
    # lilac floor: two blind round arches, a white sash in each, an oval plaque between
    xs = (W * 0.27, W * 0.73)
    F.wall(LI, 0, W, 4.1, 7.1, [Op(x, 0.9, 4.3, 1.65) for x in xs], t=0.14)
    for x in xs:
        F.sash(Op(x, 0.9, 4.3, 1.65), nx=1, nz=2, sill="#d8d4dc", t=0.14)
        F.arch_band("#c9c5d1", Op(x, 1.3, 4.12, 1.95, "round"), 0.17, 0.08)
    F.disc("#2a2c30", W / 2, 6.15, 0.16, 0.22, 0.05, 12)
    F.box(ST, 0, W, 6.98, 7.1, 0.07)
    top = sashes(F, YB, 0, W, 7.1, E, [(7.7, 1.35, xs, 0.9, 1, 3)])
    lintels(F, top, "rc_brick_or", 0.24)
    F.box(ST, 0, W, E - 0.42, E - 0.28, 0.16, always=True)
    F.box("#9a9080", 0, W, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)
    F.lantern(0.3, 4.95, 0.85, 1.25)
    F.hanging(W * 0.62, 4.85, 0.5, 0.95, 0.72, "#1f5a58", "NOODLE BAR", "#eadfb8", 0.15, "#1f5a58")
    # the side to the open space: lilac below a slanting old roof line, rough brown brick above, the stack at the top
    S = Frame(R[2], R[3], R[0], Y)
    D = S.W
    S.wall(YB, 0, D, -1.2, E)
    S.f(LI, [(0, -0.02, -1.2), (D, -0.02, -1.2), (D, -0.02, 8.1), (D - 3.2, -0.02, 6.9), (D - 6.5, -0.02, 6.1), (0, -0.02, 4.4)])
    S.box("#9a9080", 0, D, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)
    S.box(YB, D - 6.6, D - 4.8, 5.8, E + 1.0, 0.18, 0.5, "FKLR", always=True)
    S.chimney(YB, D - 5.7, 0.2, E + 0.4, E + 2.2, 1.8, 0.8, 5)
    S.box("#d8743a", D - 2.0, D - 1.1, 1.2, 2.7, 0.04)               # a plain orange board, no wording
    S.pipe(D - 0.5, 0.1, 5.2, "#6a6672")


# ------------------------------------------------------------------------------ the two pubs

def jolly_knight2():      # white sashes over a small-paned black front; its side to the open space all buff render
    Y = 7.1
    R = [(-1837.5, 6.5), (-1840.9, 0.9), (-1851.7, 7.3), (-1849.9, 10.3), (-1855.7, 13.7), (-1857.2, 11.3), (-1869.3, 18.4), (-1865.7, 24.4),
         (-1864.9, 24.0), (-1860.5, 21.4), (-1855.6, 18.5), (-1853.6, 17.3), (-1847.8, 13.9), (-1848.3, 12.9)]
    F = Frame(R[0], R[1], R[2], Y)
    BR, GR, BF, W, E = "rc_brick_br", "rc_grey", "sx_flank", F.W, 10.0
    body(BR, [R[0], R[1], R[2], R[3], R[13]], Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2])], edges={(R[2], R[3]): GR}, cap="#4a4d50")
    body(BR, [R[13], R[3], R[4], R[5], R[6], R[7], R[8], R[9], R[10], R[11], R[12]], Y - 1.4, Y + 5.4, cap="#4a4d50", edges={(R[5], R[6]): GR, (R[3], R[4]): GR})
    BK = "#191a1c"
    F.shopfront(0, W, 3.7, BK, "#111214", [("w", 1.5), ("d", 1.0), ("w", 1.5)], "THE JOLLY KNIGHT", "#cfa94c", fh=0.6, size=0.36, riser=0.9, trim="#26282b", back="#4a2c1c", mull=4, lights=0,
                goods=["#8a5a2c", "#b8803c", "#5a3a22"])
    if not K.FAR:                                                  # the small panes
        for x0, x1 in ((0.3, 2.35), (W - 2.35, W - 0.3)):
            for z in (1.3, 1.72, 2.14, 2.56):
                F.rect("#26282b", x0, x1, z - 0.018, z + 0.018, 0.05)
    xs = (1.45, W - 1.6)
    ops = sashes(F, BR, 0, W, 3.7, E, [(4.55, 1.75, xs, 1.05, 1, 3), (7.35, 1.55, xs, 1.05, 1, 3)])
    lintels(F, ops, "rc_brick_red", 0.28)
    F.railing(xs[0] - 0.62, xs[0] + 0.62, 4.5, 0.35, 0.2)
    F.quoins("rc_brick_rb", W, 3.7, E - 0.3, -1, 0.03)
    F.box("#8c8576", 0, W, E - 0.22, E, 0.1, always=True)
    F.hanging(W - 0.4, 6.7, 0.45, 0.95, 1.35, "#231a16", "JOLLY KNIGHT", size=0.15,
              art=[("#6a4030", 0.36, 0.42, 0.12, 4), ("#c0b8a8", 0.17, 0.26, 0.16, 8), ("#8a2f26", 0.1, 0.12, 0.42, 5), ("#231a16", 0.12, 0.035, 0.2, 4)])
    for x in (W * 0.5, W - 0.9):
        F.box(IRON, x - 0.1, x + 0.1, 4.0, 4.2, 0.35)
    S = Frame(R[1], R[2], R[0], Y)
    D = S.W
    right = S.loc(R[1])[0] > D / 2
    X = lambda d: D - d if right else d                             # d = metres back from the street
    span = lambda a, b: (min(X(a), X(b)), max(X(a), X(b)))
    S.wall(BF, 0, D, -1.2, E)
    S.box(BR, *span(0, 0.3), -1.0, E, 0.02, 0.0, "FLR")             # only the front wall's own brick edge shows
    S.box("#8f8a80", 0, D, E, E + 0.08, 0.05, 0.3, "FKLRT", always=True)
    if not K.FAR:
        for d, w, h in ((1.2, 0.5, 2.6), (2.6, 0.7, 4.4), (4.6, 0.4, 1.8), (6.4, 0.8, 5.2), (8.1, 0.45, 2.2), (9.8, 0.6, 3.6)):      # plain smooth render, rain-stained from the coping down
            x = X(d)
            for k, m in ((1.0, "sx_flank_dk1"), (0.55, "sx_flank_dk2")):
                S.f(m, [(x - w * 0.15 * k, -0.006 - 0.004 * (1 - k), E - h * k), (x + w * 0.15 * k, -0.006 - 0.004 * (1 - k), E - h * k), (x + w * k, -0.006 - 0.004 * (1 - k), E), (x - w * k, -0.006 - 0.004 * (1 - k), E)])
        S.rect("sx_flank_dk1", *span(0.3, D), -0.9, 0.9, -0.005)
    S.box("#80786a", *span(0.3, D), -0.9, 0.3, 0.04, always=True)
    S.pipe(X(11.4), 0.1, E - 0.4)
    F.chimney(BR, 0.7, 6.0, E - 0.4, E + 2.4, 0.8, 1.6, 4)


def kings_head2():        # three wide bays, every head gently curved; dark letters edged with gilt; tiles and black fascia below
    Y = 6.9
    R = [(-1848.3, 12.9), (-1837.5, 6.5), (-1831.0, 19.6), (-1848.6, 26.9), (-1851.7, 20.6), (-1853.6, 17.3), (-1847.8, 13.9)]
    CR, WR, TL, BK = "sx_hotel", "rc_render", "rc_glaze", "#17181a"
    F, S = Frame(R[1], R[2], R[4], Y), Frame(R[2], R[3], R[1], Y + 0.1)
    E, E2, W, SW = 9.5, 7.6, F.W, S.W
    M = back(S, SW - 9.2, 0)                                        # where the hotel ends and the lower house begins
    body(CR, [R[1], R[2], M, R[6], R[0]], Y - 1.2, Y + E, skip=[(R[1], R[2]), (R[2], M)])
    roof("ch_slate", CR, quad(F, [R[1], R[2], M, R[6]]), Y + E, 1.9, "hip", 0.25)
    low = [M, R[3], R[4], R[5], R[6]]
    body(WR, low, Y - 1.2, Y + E2, skip=[(M, R[3]), (M, R[6])])
    roof("rc_tile", WR, quad(S, [M, R[3], R[4], R[6]]), Y + E2, 2.4, "hip", 0.25)

    def pub_window(G, o, n):
        G.frame(o, "#1f2022", 0.22, 0.09, 0.06)
        G.pane(("rc_glass", "#ffb060"), o, 0.22) if not K.FAR else None
        G.bars(o, "#3a3e42", 0.22, n * 3 - 1, 4, 0.025, 0.02)
        for i in range(1, n):
            x = o.x0 + o.w * i / n
            G.box("#26282a", x - 0.05, x + 0.05, o.z0, o.z1, 0.08 - 0.22, 0.22, "FLR")
        G.box("#b9b2a2", o.x0 - 0.08, o.x1 + 0.08, o.z0 - 0.11, o.z0, 0.08)

    def fascia(G, x0, x1):
        G.box("#2a2c2e", x0, x1, -0.6, 0.18, 0.06)
        G.box(BK, x0, x1, 3.1, 3.76, 0.18, always=True)
        G.cornice(BK, x0, x1, 3.76, [(0.28, 0.1), (0.44, 0.12)], ret=False)
        for z in (3.16, 3.68):
            G.box(GOLD, x0, x1, z, z + 0.02, 0.19, 0.0, "F")

    # High Street, from the College Yard corner: corner leaf, tile pier, window over the cellar hatch, door, blank panel, window
    leaf, wl, door, wr = Op(0.5, 0.72, 0.05, 2.75), Op(2.9, 2.3, 1.0, 1.85), Op(W / 2 + 0.1, 1.45, 0.05, 2.8), Op(W - 2.6, 2.3, 1.0, 1.85)
    F.wall(TL, 0, W, -0.6, 3.1, [leaf, wl, door, wr], t=0.22, reveal="#3a1a14")
    F.door(leaf, "#16171a", 0.22, glazed=0.6, light=0.5)
    F.door(door, "#1d1512", 0.22, glazed=0.5, leaves=2, light=0.6)
    for o in (wl, wr):
        pub_window(F, o, 3)
    F.box(BK, 2.3, 3.5, -0.1, 0.55, 0.05)
    for s in (-1, 1):
        x = door.cx + s * 0.95
        F.box(BK, x - 0.13, x + 0.13, -0.3, 3.1, 0.13)
        scroll_console(F, x, 2.95, 3.76, "#222428", 0.3, 0.32)
    F.box("#1f2022", 9.05, 10.1, 1.0, 2.6, 0.05)
    F.box("#c9c2b0", 9.12, 10.03, 1.07, 2.53, 0.06)
    fascia(F, 0, W)
    F.text("FAMILY HOTEL", 3.4, 3.42, 0.2, 0.36, "#e0b654", 4.6)
    F.text("KING'S HEAD", door.cx, 3.42, 0.2, 0.3, "#e0b654", 1.45)
    F.text("COMMERCIAL HOTEL", W - 3.2, 3.42, 0.2, 0.36, "#e0b654", 5.2)
    if not K.FAR:                                                   # fan of wrought iron over the door
        c, z = door.cx, 3.98
        for i in range(11):
            a = math.pi * (i + 0.5) / 11
            p = (c + 0.95 * math.cos(a), -0.3, z + 0.8 * math.sin(a))
            F.beam(IRON, (c + 0.16 * math.cos(a), -0.3, z + 0.14 * math.sin(a)), p, 0.025)
            F.disc(IRON, p[0], p[2], 0.08, 0.08, 0.31, 6, 0.02)
        q = [(c + 0.62 * math.cos(math.pi * i / 10), -0.3, z + 0.5 * math.sin(math.pi * i / 10)) for i in range(11)]
        for a, b in zip(q, q[1:]):
            F.beam(IRON, a, b, 0.025)
        F.beam(IRON, (c - 1.1, -0.3, z + 0.02), (c + 1.1, -0.3, z + 0.02), 0.035)
    NV = "#1c2740"
    xs = (2.9, W / 2 + 0.1, W - 2.6)
    ops = [Op(x, 1.8, z, h, "seg", 0.18) for z, h in ((4.55, 1.72), (7.3, 1.62)) for x in xs]      # the upper row nearly as tall as the lower
    F.wall(CR, 0, W, 3.98, E, ops, t=0.14)
    for o in ops:                                                   # small-paned, a narrow side light at each edge
        light(F, o, NV, (0.17, 0.83), 5, 3, 0.14, o.cx < 4, None, "#ded6c4", glass="sx_glass")
        if not K.FAR:
            zm = o.z0 + o.h * 0.52
            F.box(NV, o.x0 + o.w * 0.17, o.x0 + o.w * 0.83, zm - 0.03, zm + 0.03, -0.07, 0.14, "FTB")
    for t, x in (("KING'S", xs[0]), ("HEAD", xs[1]), ("HOTEL", xs[2])):
        F.text(t, x, 6.83, 0.07, 0.5, "#2f3943", 3.4)
    F.box("#26282a", 0, W, E - 0.16, E - 0.02, 0.24, always=True)       # black gutter
    F.hanging(0.32, 6.05, 0.55, 1.2, 0.75, "#14181a", "KING'S HEAD", "#d9b45c", 0.2)
    F.box("#f0eee6", 0.7, 1.9, 4.3, 4.6, 0.03)
    F.box(IRON, 0.73, 1.87, 4.33, 4.57, 0.04)
    F.text("HIGH STREET", 1.3, 4.45, 0.05, 0.13, "#f0eee6", 1.02)
    F.lantern(W - 0.5, 4.75, 0.8)
    # College Yard: the hotel's white return, then a black pipe and the lower white house
    a = SW - 9.2
    w1 = Op(SW - 2.0, 1.5, 1.0, 1.85)
    d1 = Op(SW - 4.6, 1.0, 0.05, 2.75)
    w2 = Op(SW - 6.9, 1.9, 1.0, 1.85)
    S.wall(TL, a, SW, -0.6, 3.1, [w1, d1, w2], t=0.22, reveal="#3a1a14")
    S.door(d1, "#20262c", 0.22, glazed=0.5, light=0.6)
    pub_window(S, w1, 2)
    pub_window(S, w2, 2)
    fascia(S, a, SW)
    S.text("WINES & SPIRITS", SW - 4.6, 3.42, 0.2, 0.34, "#e0b654", 6.4)
    up = [Op(SW - 6.4, 1.05, 7.35, 1.35), Op(SW - 2.1, 1.05, 4.75, 1.65), Op(SW - 6.4, 1.05, 4.75, 1.65)]
    blank = Op(SW - 2.1, 1.05, 7.35, 1.35)
    S.wall(WR, a, SW, 3.98, E - 0.1, up + [blank], t=0.12)
    for o in up:
        S.sash(o, NV, 2, 3, "#dcd8cc", t=0.12)
    S.pane("#e9e6dc", blank, 0.12) if not K.FAR else None
    S.box("#26282a", a, SW, E - 0.26, E - 0.12, 0.24, always=True)
    S.hanging(SW - 4.3, 5.6, 0.45, 0.8, 0.95, "#5a1f1c", "KING'S HEAD", "#d9b45c", 0.12)
    S.pipe(a + 0.06, 0.1, E - 0.4)
    big = [Op(a - 2.0, 1.9, 1.35, 1.75), Op(a - 2.0, 1.8, 4.55, 1.45)]
    more = [Op(a - 6.6, 1.5, 1.35, 1.75), Op(a - 6.6, 1.5, 4.55, 1.45)]
    S.wall(WR, 0, a, -0.8, E2 - 0.1, big + more, t=0.14)
    for o in big + more:
        light(S, o, "#2b3036", (1 / 3.0, 2 / 3.0), 8, 3, 0.14, None, None, "#c9c4b6")
    S.lantern(a - 0.55, 3.75, 0.7, 1.1)
    S.box("#2d3440", a - 4.35, a - 3.65, 2.2, 6.4, 0.09)
    S.box("#d8b25a", a - 4.32, a - 4.29, 2.25, 6.35, 0.095, 0.0, "F")
    S.box("#d8b25a", a - 3.71, a - 3.68, 2.25, 6.35, 0.095, 0.0, "F")
    if not K.FAR:
        for i, ch in enumerate("KINGS HEAD"):                        # the name set upright, letter under letter
            if ch != " ":
                S.text(ch, a - 4.0, 6.05 - i * 0.4, 0.105, 0.3, "#d8b25a", 0.6)
    S.box("#d9d5c8", 0, a, -0.8, 0.3, 0.05)
    F.chimney("rc_brick_br", 0.9, 5.0, E, E + 3.4, 0.9, 1.6, 4)
    F.chimney("rc_brick_br", W - 0.9, 5.0, E, E + 3.4, 0.9, 1.6, 4)


# ------------------------------------------------------------------------------ the row past the Corn Exchange

def cellar_bar():         # three bays of brown brick; door in the left third, a wide low white arch beside it
    Y = 7.0
    R = [(-1829.6, 1.5), (-1831.1, 2.5), (-1828.5, 7.1), (-1821.8, 3.2), (-1820.1, 2.2), (-1818.8, 2.3), (-1808.7, -3.1), (-1811.0, -6.4),
         (-1816.2, -3.7), (-1817.4, -5.7)]
    F = Frame(R[1], R[2], R[4], Y)
    BR, BK, W, E = "rc_brick_br", "#141517", F.W, 9.4
    body(BR, R, Y - 1.4, Y + E, skip=[(R[1], R[2])], cap="#4a4d50")
    d = Op(0.85, 0.95, 0.02, 2.2)
    big = Op(3.35, 3.2, 0.85, 1.15, "seg", 0.6)
    F.wall(BK, 0, W, -0.6, 3.6, [big, d], t=0.18)
    F.door(d, "#1d1f22", 0.18, glazed=0.0)
    F.cornice("#2a2c2f", 0.22, 1.48, 2.42, [(0.12, 0.1), (0.26, 0.1)], ret=False)
    F.display(big, 0.18, "#4a342a", ["#8a6a4a", "#c8b088", "#6a4a34", "#e0d8c8"], 0.9)
    F.frame(big, WHITE, 0.18, 0.1, 0.1)
    F.arch_band(WHITE, big, 0.13, 0.06, foot=False)
    F.bars(big, WHITE, 0.18, 2, 0, 0.1, 0.09)
    F.rect("#a9b3b6", big.x0, big.x1, 0.9, 1.25, 0.15) if not K.FAR else None
    F.box(WHITE, big.x0 - 0.1, big.x1 + 0.1, 0.72, 0.85, 0.12)
    F.cornice("#2a2c2f", 0, W, 3.35, [(0.12, 0.1), (0.26, 0.15)], ret=False)
    F.text("CELLAR BAR", 3.35, 3.1, 0.02, 0.23, "#e6e2d6", 3.0)
    xs = (0.95, W / 2, W - 0.95)
    ops = sashes(F, BR, 0, W, 3.6, E, [(4.3, 1.75, xs, 1.05, 0, 1), (7.0, 1.35, xs, 1.05, 0, 1)], sill="#24262a", arch="seg", rise=0.17)
    for o in ops:                                                   # low arched heads of brick with a white keystone
        F.arch_band("rc_brick_red", o, 0.24, 0.02, foot=False)
        F.box("#ece9df", o.cx - 0.11, o.cx + 0.11, o.top - 0.04, o.top + 0.3, 0.07)
    F.box("#8f8a80", 0, W, E, E + 0.1, 0.08, 0.3, "FKLRT", always=True)
    F.pipe(W - 0.1, 0.1, E - 0.4, "#c9b896")
    Ret = Frame(R[0], R[1], R[4], Y)
    Ret.box(BK, 0, Ret.W, -0.6, 3.6, 0.01)
    F.chimney(BR, W - 0.5, 4.0, E - 0.4, E + 2.6, 0.7, 1.5, 4)


def wine_shop2():         # cream front, an arch at each end, green doors, small-paned window, a dark board with hollow-cut ends
    Y = 6.9
    R = [(-1824.8, 13.6), (-1828.5, 7.1), (-1821.8, 3.2), (-1818.1, 9.6)]
    F = Frame(R[0], R[1], R[2], Y)
    BR, CR, GN, W, E = "rc_brick_or", "#ebe5c8", "#1f5a34", F.W, 10.0
    body(BR, R, Y - 1.4, Y + E, skip=[(R[0], R[1])], cap="#4a4d50")
    d1, d2 = Op(0.98, 1.2, 0.05, 2.55, "round"), Op(W - 1.06, 1.38, 0.05, 2.46, "round")
    mid = Op(3.72, 2.66, 0.85, 1.8)
    F.wall(CR, 0, W, -0.6, 3.75, [d1, d2, mid], t=0.3)
    for o in (d1, d2):
        F.door(Op(o.cx, o.w, o.z0, 2.2), GN, 0.3, panel="#2a6e42")
        F.pane(CR, Op(o.cx, o.w, o.z1 - 0.01, 0.01, "round"), 0.3) if not K.FAR else None
        F.rect(("rc_glass", "#ffb060"), o.x0, o.x1, 2.25, o.z1, 0.29) if not K.FAR else None
        F.arch_band("#f4efd8", o, 0.16, 0.12)
        F.arch_band(CR, o, 0.27, 0.05)
    F.disc("#b8944e", d1.cx, 2.88, 0.18, 0.22, -0.2, 10, 0.1)        # one gilt mask, in the left arch only
    F.blob("#cfae62", d1.cx, 0.18, 2.86, 0.1)
    for x0, x1 in ((d1.x1 + 0.32, mid.x0 - 0.1), (mid.x1 + 0.1, d2.x0 - 0.32)):      # a green-framed panel on the wall each side of the window
        F.box(GN, x0, x1, 1.0, 2.62, 0.05)
        F.box("#e9e2bd", x0 + 0.05, x1 - 0.05, 1.06, 2.56, 0.06)
        for dx, z, c in ((0, 2.02, "#5f7f42"), (-0.055, 1.92, "#5f7f42"), (0.055, 1.92, "#5f7f42"), (0, 1.86, "#6d4f78"), (-0.04, 1.8, "#6d4f78"), (0.04, 1.8, "#6d4f78"), (0, 1.73, "#6d4f78")):
            F.disc(c, (x0 + x1) / 2 + dx, z, 0.035, 0.04, 0.065, 8, 0.005)
        for z in (1.5, 1.42, 1.34):
            F.rect("#8a8463", x0 + 0.1, x1 - 0.1, z, z + 0.02, -0.062)
    F.display(mid, 0.3, "#3a4a34", ["#5a1f24", "#2f4a2c", "#7a5a2c", "#8a2f34", "#3c5a3a"], 0.8)
    F.frame(mid, GN, 0.3, 0.09, 0.09)
    F.bars(mid, GN, 0.3, 5, 3, 0.05, 0.07)
    F.box(GN, 0, W, -0.6, 0.4, 0.05)
    for x in (2.6, mid.cx, 4.9):
        F.box("#16301f", x - 0.18, x + 0.18, 0.1, 0.28, 0.06)
    F.box(GN, mid.x0 - 0.15, mid.x1 + 0.15, 0.7, 0.85, 0.14)
    a, b, z0, z1, fl = mid.x0 - 0.06, mid.x1 + 0.06, 2.8, 4.12, 0.72      # the board: each end one smooth hollow curve, widest at the top
    BD = "#434b50"
    if K.FAR:
        F.box(BD, a - 0.3, b + 0.3, z0, z1, 0.14, always=True)
    else:
        n = 9
        ed = [(fl * (1 - math.cos(math.pi / 2 * k / n)), z0 + (z1 - 0.08 - z0) * math.sin(math.pi / 2 * k / n)) for k in range(n + 1)] + [(fl, z1)]
        for (g0, za), (g1, zb) in zip(ed, ed[1:]):
            F.f(BD, [(a - g0, -0.15, za), (b + g0, -0.15, za), (b + g1, -0.15, zb), (a - g1, -0.15, zb)])
            for s, x in ((-1, a), (1, b)):
                q = [(x + s * g0, -0.15, za), (x + s * g0, 0, za), (x + s * g1, 0, zb), (x + s * g1, -0.15, zb)]
                F.f("#33393d", q if s > 0 else q[::-1])
                e0, e1 = (x + s * (g0 - 0.07), za), (x + s * (g1 - 0.07), zb)
                F.beam("#c9b26a", (e0[0], -0.155, e0[1]), (e1[0], -0.155, e1[1]), 0.022, 0.012)
        F.box(BD, a, b, z0, z0 + 0.02, 0.149, 0.0, "B")
        F.box("#33393d", a - fl, b + fl, z1 - 0.01, z1 + 0.05, 0.2, 0.0)
        F.rect("#c9b26a", a + 0.07, b - 0.07, z0 + 0.06, z0 + 0.08, -0.156)
        F.rect("#c9b26a", a - fl + 0.07, b + fl - 0.07, z1 - 0.08, z1 - 0.06, -0.156)
    F.text("WINE MERCHANT", mid.cx, 3.5, 0.165, 0.36, "#dccf9c", 2.9)
    F.box("#f4efd8", 0, a - fl, 3.68, 3.8, 0.14)
    F.box("#f4efd8", b + fl, W, 3.68, 3.8, 0.14)
    xs = (1.2, W / 2, W - 1.2)
    ops = sashes(F, BR, 0, W, 3.75, E, [(4.55, 1.75, xs, 1.05, 1, 3), (7.25, 1.5, xs, 1.05, 1, 3)], sill="#6a6c6e")
    lintels(F, ops, "rc_brick_red", 0.26)
    F.box("#8f8a80", 0, W, E, E + 0.1, 0.08, 0.3, "FKLRT", always=True)
    F.hanging(W * 0.33, 6.7, 0.3, 0.8, 0.8, "#2b2f2c", "WINES", "#dccf9c", 0.16, scroll=False,
              art=[("#6a2f4a", 0.1, 0.1, 0.12, 8), ("#6a2f4a", 0.16, 0.1, 0.24, 8), ("#4f7440", 0.08, 0.06, 0.34, 5)])
    F.chimney(BR, W - 0.5, 3.4, E - 0.4, E + 2.6, 0.8, 1.6, 4)


def fishmonger2():        # orange brick with raised strips and stone bands, a cut corner, slate-blue woodwork, a wide teal arch
    Y = 6.75
    R = [(-1823.1, 16.4), (-1824.8, 13.6), (-1818.1, 9.6), (-1804.9, 1.9), (-1803.1, 5.4), (-1801.9, 4.9), (-1801.4, 6.0), (-1820.9, 17.1)]
    C5 = (-1814.6, 13.5)
    F, S, T = Frame(R[0], R[1], R[2], Y), Frame(R[7], R[6], R[2], Y - 0.35), Frame(R[0], R[7], R[2], Y - 0.1)
    BR, BL, TE, SN, E, W = "sx_fish", "#4c6076", "#2e6470", "#d3c39c", 10.6, F.W
    body(BR, [R[0], R[1], R[2], C5, R[7]], Y - 1.4, Y + E, skip=[(R[0], R[1]), (R[0], R[7]), (R[7], C5)], cap="#4a4d50")
    body("rc_brick_br", [R[2], R[3], R[4], R[5], R[6], C5], Y - 2.2, Y + 6.0, skip=[(R[6], C5)], cap="#4a4d50")
    n = 7.3
    far_right = S.loc(R[7])[0] > 1
    x0, x1 = (S.W - n, S.W) if far_right else (0, n)

    def ground(G, a, b, dz, arches_, words):
        """Slate-blue carved wood from a to b: an entablature, big consoles, and wide low arches of teal folding doors."""
        ops = [Op(c, w, 0.05 if kind == "d" else 0.02, h, "round" if kind == "d" else "seg", r) for c, w, h, r, kind in arches_]
        G.wall(BL, a, b, -0.8, 3.1 + dz, ops, t=0.22)
        for o, (c, w, h, r, kind) in zip(ops, arches_):
            G.arch_band("#5a7088", o, 0.1, 0.05, foot=False)
            if K.FAR:
                continue
            if kind == "d":
                G.door(o, TE, 0.22, glazed=0.7)
                for k in range(3):                                  # three steps
                    G.box("#a8a294", o.x0 - 0.1, o.x1 + 0.1, -0.7, 0.05 - k * 0.17, 0.2 + k * 0.24)
                continue
            m = max(3, int(round(o.w / 0.5)))
            zt = o.z1 - 0.06
            for k in range(m):
                p, q = o.x0 + o.w * k / m, o.x0 + o.w * (k + 1) / m
                G.rect(TE, p, q, o.z0, zt, 0.2)
                G.rect(("rc_glass", "#ffb868"), p + 0.07, q - 0.07, 1.05, zt - 0.1, 0.185)
                G.box("#24535e", p + 0.08, q - 0.08, 0.18, 0.85, -0.17, 0.2, "FLRT")
                G.rect("#1f4750", p - 0.012, p + 0.012, o.z0, zt, 0.18)
            G.f(("rc_glass", "#ffb868"), [(o.x0, 0.2, zt), (o.x1, 0.2, zt)] + [(x, 0.2, z) for x, z in o.curve()])
            G.box(TE, o.x0, o.x1, zt - 0.05, zt + 0.06, -0.12, 0.2, "FTB")
            for k in range(1, 4):
                x = o.x0 + o.w * k / 4
                G.rect(TE, x - 0.03, x + 0.03, zt, o.z1 + o.rise * (0.62 if k != 2 else 0.95), 0.17)
        G.box("#262f3a", a, b, 3.1 + dz, 3.62 + dz, 0.12, always=True)
        G.box(BL, a, b, 3.02 + dz, 3.1 + dz, 0.16)
        G.cornice(BL, a, b, 3.62 + dz, [(0.2, 0.08), (0.34, 0.12)], ret=False)
        for x in (a + 0.17, b - 0.17):
            G.box(BL, x - 0.17, x + 0.17, -0.7, 2.7 + dz, 0.09)
            G.box("#41546a", x - 0.09, x + 0.09, 0.4, 2.4, 0.11)
            G.box("#5a7088", x - 0.2, x + 0.2, 2.55 + dz, 2.7 + dz, 0.2)
            scroll_console(G, x, 2.8 + dz, 3.95 + dz, "#5a7088", 0.32, 0.3)
        if words:
            G.text(words, (a + b) / 2, 3.35 + dz, 0.135, 0.3, "#c0604a", (b - a) * 0.6)

    def upper(G, a, b, zb, top, cols, w, mull, strips):
        ops = [Op(c, w, z + zb, h) for z, h in ((4.45, 1.75), (7.45, 1.6)) for c in cols]
        G.wall(BR, a, b, zb + 3.8, top, ops, t=0.16)
        for o in ops:                                               # white casements with a top bar
            light(G, o, "#eeece4", mull, 0, 0, 0.16, None, 0.7, None)
            G.box(SN, o.x0 - 0.12, o.x1 + 0.12, o.z0 - 0.14, o.z0, 0.12)
            G.box(SN, o.x0 - 0.1, o.x1 + 0.1, o.z1, o.z1 + 0.16, 0.07)
        for x in strips:                                            # raised brick strips
            G.box(BR, x - 0.16, x + 0.16, zb + 3.85, top, 0.1)
            G.box(BR, x - 0.07, x + 0.07, zb + 3.85, top - 0.2, 0.15)
        for z in (zb + 6.85, zb + 9.6):
            G.box(SN, a, b, z, z + 0.14, 0.17, always=True)
            G.box("rc_brick_red", a, b, z - 0.1, z, 0.13)

    def gablet(G, c, w, z):                                         # small curved gable standing on the parapet, with a ball
        s = Op(c, w, z, 0.35, "seg", w * 0.34)
        G.box(BR, s.x0, s.x1, z, z + 0.35, 0.05, 0.25, "FKLR", always=True)
        G.f(BR, [(s.x0, -0.05, s.z1), (s.x1, -0.05, s.z1)] + [(x, -0.05, q) for x, q in s.curve()])
        G.f(BR, [(s.x1, 0.25, s.z1), (s.x0, 0.25, s.z1)] + [(x, 0.25, q) for x, q in s.curve()[::-1]])
        G.arch_band(SN, s, 0.1, 0.1, foot=False)
        G.cyl(SN, c, 0.08, s.top, s.top + 0.22, 0.06, n=6)
        G.blob(SN, c, 0.08, s.top + 0.32, 0.13)

    ground(F, 0, W, 0.0, [(W / 2, W - 0.86, 2.0, 0.62, "w")], "OYSTERS")
    upper(F, 0, W, 0.0, E, (W / 2,), 1.95, (0.25, 0.5, 0.75), (0.17, W - 0.17))
    ground(T, 0, T.W, 0.1, [(T.W / 2, 0.95, 2.05, 0, "d")], "")
    upper(T, 0, T.W, 0.1, E + 0.1, (T.W / 2,), 1.0, (0.5,), (0.16, T.W - 0.16))
    ground(S, x0, x1, 0.35, [(x0 + 1.95, 2.5, 2.2, 0.62, "w"), (x1 - 1.95, 2.5, 2.2, 0.62, "w")], "OYSTERS & CRAB")
    upper(S, x0, x1, 0.35, E + 0.35, (x0 + 1.9, x1 - 1.9), 1.95, (0.25, 0.5, 0.75), (x0 + 0.17, (x0 + x1) / 2, x1 - 0.17))
    for G, a, b, z in ((F, 0, W, E), (T, 0, T.W, E + 0.1), (S, x0, x1, E + 0.35)):
        G.box(SN, a, b, z, z + 0.12, 0.12, 0.25, "FKLRTB", always=True)
    gablet(F, W / 2, 1.7, E + 0.12)
    gablet(T, T.W / 2, 1.2, E + 0.22)
    gablet(S, x0 + 1.9, 1.8, E + 0.47)
    gablet(S, x1 - 1.9, 1.8, E + 0.47)
    a, b = (0, x0) if far_right else (x1, S.W)
    xs = [a + (b - a) * (i + 0.5) / 5 for i in range(5)]
    sashes(S, "rc_brick_br", a, b, -1.2, 6.35, [(1.2, 1.6, xs, 1.0, 1, 3), (3.9, 1.5, xs, 1.0, 1, 3)])
    # the long teal board on its iron arm, held by two stays
    if not K.FAR:
        x = 0.42 if F.loc(R[0])[0] < 1 else W - 0.42
        z, o0, o1 = 8.35, 0.5, 1.15
        F.beam(IRON, (x, 0, z), (x, -1.35, z), 0.05)
        for dx in (-0.35, 0.35):
            F.beam(IRON, (x + dx, -0.03, z + 1.1), (x, -1.3, z + 0.02), 0.025)
        for m, g, t in (("#1f4750", 0.0, 0.05), (TE, 0.05, 0.062)):
            F.box(m, x - t, x + t, 5.55 + g, z - 0.12 - g, o1 - g, -(o0 + g), "FKLRTB")
        F.text("OYSTERS", x - 0.07, 7.1, (o0 + o1) / 2, 0.16, "#d9d2bf", 0.52, "L")
        F.text("OYSTERS", x + 0.07, 7.1, (o0 + o1) / 2, 0.16, "#d9d2bf", 0.52, "R")
    F.chimney(BR, W / 2, 4.6, E - 0.4, E + 2.6, 0.7, 1.4, 3)


def coffee_house2():      # red-orange brick with heavy white stone dressings to the street, plain brick to Northgate
    Y = 6.7
    R = [(-1814.8, 37.9), (-1818.2, 31.0), (-1799.0, 20.0), (-1795.3, 26.6)]
    F, S = Frame(R[0], R[1], R[2], Y), Frame(R[1], R[2], R[0], Y - 0.2)
    BR, SN, GG, RD, W, E = "rc_brick_red", "#e6e0d0", "#333c3a", "#24433a", F.W, 10.6
    body(BR, R, Y - 1.6, Y + E, skip=[(R[0], R[1]), (R[1], R[2])], cap="#4a4d50")
    F.shopfront(0, W, 3.8, GG, RD, [("w", 2.2), ("d", 1.1), ("w", 2.2)], "COFFEE HOUSE", "#efe9da", size=0.36, back="#8a6240", goods=["#4a2e1e", "#d8c4a0", "#8a5a34", "#e8e0d0"], trim="#3f4a47", mull=1)
    xs = (1.3, W / 2, W - 1.3)
    ops = sashes(F, BR, 0, W, 3.8, E, [(4.7, 1.95, xs, 1.1, 0, 1), (7.75, 1.55, xs, 1.1, 0, 1)], sill=SN)
    for v in ops:
        F.box(SN, v.x0 - 0.22, v.x0, v.z0, v.z1, 0.09)
        F.box(SN, v.x1, v.x1 + 0.22, v.z0, v.z1, 0.09)
        F.box(SN, v.x0 - 0.3, v.x1 + 0.3, v.z1, v.z1 + 0.26, 0.13)
        F.box(SN, v.cx - 0.14, v.cx + 0.14, v.z1, v.z1 + 0.4, 0.19)
        F.box(SN, v.x0 - 0.26, v.x1 + 0.26, v.z0 - 0.2, v.z0, 0.14)
    F.quoins(SN, 0, 3.9, E - 0.5, 1, 0.07, 0.62, 0.4, 0.36)
    F.quoins(SN, W, 3.9, E - 0.5, -1, 0.07, 0.62, 0.4, 0.36)
    F.box(SN, 0, W, 7.2, 7.38, 0.1)
    F.cornice(SN, 0, W, E - 0.4, [(0.14, 0.14), (0.26, 0.12), (0.46, 0.14)], ret=False)
    F.box(BR, 0, W, E, E + 0.7, 0.0, 0.3, "FKLRT", always=True)
    F.box(SN, 0, W, E + 0.7, E + 0.82, 0.08, 0.34, "FKLRTB", always=True)
    SW = S.W
    right = S.loc(R[1])[0] > 1
    x0, x1, sg = (SW - 3.4, SW, -1) if right else (0, 3.4, 1)
    S.shopfront(x0, x1, 4.0, GG, RD, [("w", 2.0)], "COFFEE", "#efe9da", size=0.3, back="#8a6240", trim="#3f4a47")
    X = lambda d: SW - d if right else d
    S.wall(BR, x0, x1, 4.0, E + 0.2)
    a, b = (0, x0) if right else (x1, SW)
    odd = [Op(X(4.8), 1.15, 5.0, 1.6), Op(X(8.6), 0.85, 5.2, 1.2), Op(X(9.8), 0.7, 5.2, 1.2), Op(X(8.4), 0.85, 8.1, 1.1), Op(X(12.4), 0.95, 8.2, 1.1),
           Op(X(6.4), 0.5, 8.6, 0.6), Op(X(13.0), 1.0, 5.1, 1.5), Op(X(14.0), 1.1, 1.3, 1.3), Op(X(17.6), 1.0, 5.1, 1.4)]
    dn = Op(X(11.4), 1.0, -0.3, 2.3)
    S.wall(BR, a, b, -1.4, E + 0.2, odd + [dn])
    for o in odd:                                                     # few, small and uneven
        S.sash(o, WHITE if o.h > 0.7 else "#4a4c4e", 1 if o.h > 0.7 else 0, 1, SN)
        S.box(SN, o.x0 - 0.1, o.x1 + 0.1, o.z1, o.z1 + 0.2, 0.05)
    S.door(dn, "#2a2c2e", 0.16)
    S.box("#ddd8cc", *sorted((X(4.1), X(6.0))), 0.5, 3.1, 0.03)       # a painted-out patch
    S.quoins(SN, SW if right else 0, 4.1, E - 0.3, sg, 0.07, 0.8, 0.5, 0.36)
    S.beam("#26282a", (X(6.6), -0.08, 6.3), (X(10.6), -0.08, 5.6), 0.09)
    S.pipe(X(7.4), 0.0, E - 0.2)
    S.box("#3a3c3e", 0, SW, E + 0.2, E + 0.32, 0.18, 0.3, "FKLRTB", always=True)
    S.chimney(BR, X(9.0), 1.0, E, E + 1.8, 1.6, 0.8, 4)


# ------------------------------------------------------------------------------ Chertsey's Gate, and the shop with two curved gables

GC, GX = (-1832.23, 35.93), (-0.8412, 0.5408)     # middle of the gate, and the lane's direction through it (away from the street)


def gate2():              # weatherboarded house stepping out twice over a low stone arch; its back flush, a turret at the yard corner
    Y = 6.75
    L, WD, b = 9.2, 9.0, 4.35
    V = (0.5408, 0.8412)
    P = lambda u, v: (GC[0] + GX[0] * u + V[0] * v, GC[1] + GX[1] * u + V[1] * v)
    a, T = L / 2, 4.45
    F, B = Frame(P(-a, -b), P(-a, b), P(a, 0), Y), Frame(P(a, -b), P(a, b), P(-a, 0), Y)
    W, m = F.W, F.W / 2
    RU, AS, FL = "sx_rubble", "rc_ashlar", "rc_flint"
    side = 1 if F.loc(P(-a, -b))[0] > m else -1                     # which way the open flank lies, seen from the street
    HW, RS = 3.5, 1.5
    for G, back_ in ((F, False), (B, True)):
        o = Op(m, HW, -0.6, 2.85, "seg", RS)
        G.wall(RU, 0, W, -0.6, T, [o], t=0.5, reveal=AS)
        G.arch_band(AS, o, 0.24, 0.05)
        G.arch_band("#8f7f62", o, 0.1, 0.1)
        G.arch_band("#a08f70", Op(m, HW + 0.48, -0.6, 2.85, "seg", RS + 0.24), 0.12, 0.13, foot=False)
        if not K.FAR:
            pr = o
            for w, y0, col in ((0.1, 0.14, "#8a7a5e"), (0.2, 0.28, "#766850"), (0.3, 0.42, "#655943")):      # inner orders, stepping in
                i = Op(m, HW - w * 2, -0.6, 2.85, "seg", RS - w)
                c, d = [(pr.x1, pr.z0)] + pr.curve() + [(pr.x0, pr.z0)], [(i.x1, i.z0)] + i.curve() + [(i.x0, i.z0)]
                for q in range(len(c) - 1):
                    G.f(col, [(c[q][0], y0, c[q][1]), (c[q + 1][0], y0, c[q + 1][1]), (d[q + 1][0], y0, d[q + 1][1]), (d[q][0], y0, d[q][1])])
                pr = i
            # the inside of this end wall, seen from the passage: white round the arch, and the arch's own thickness
            yi, xa, xb, zt = 0.5, m - 1.79, m + 1.79, 4.4
            c = [(pr.x1, pr.z0)] + pr.curve() + [(pr.x0, pr.z0)]
            for p, q in zip(c, c[1:]):
                G.f("#8a8172", [(p[0], 0.42, p[1]), (q[0], 0.42, q[1]), (q[0], yi, q[1]), (p[0], yi, p[1])])
                if p[0] - q[0] > 1e-4:
                    G.f("rc_render", [(p[0], yi, p[1]), (q[0], yi, q[1]), (q[0], yi, zt), (p[0], yi, zt)])
            for x0, x1 in ((xa, pr.x0), (pr.x1, xb)):
                G.f("rc_render", [(x1, yi, -0.6), (x0, yi, -0.6), (x0, yi, zt), (x1, yi, zt)])
            # square-set surround on the street side; bands of flint and stone, weak in front and strong behind
            if not back_:
                for s in (-1, 1):
                    G.box("#97876a", m + s * 2.5 - 0.09, m + s * 2.5 + 0.09, -0.3, 4.1, 0.12)
                G.box("#97876a", m - 2.59, m + 2.59, 4.0, 4.16, 0.14)
            i, z = 0, -0.3
            rim = Op(m, HW + 0.75, -0.6, 2.85, "seg", RS + 0.36)
            while z < 4.2:
                h = 0.3 if i % 2 else 0.24
                xx = [p[0] for p in rim.curve(n=16) if p[1] > z - 0.02] if z > 2.2 else [m + 2.15]
                r = (max(xx) - m) if xx else 0.0
                if not back_:
                    r = max(r, 2.6)
                    mt, u = ((FL, 0.03) if i % 2 else (AS, 0.045))
                else:
                    mt, u = ((FL, 0.035) if i % 2 else (AS, 0.05))
                for x0, x1 in ((0.0, m - r), (m + r, W)):
                    if back_ or i % 4 in (0, 1):
                        G.box(mt, x0, x1, z, min(z + h, 4.3), u, 0.0, "FLRT")
                z += h
                i += 1
    # the passage: rough walls and ceiling painted white; a blocked brick arch, a black door, a black boxed pipe
    pa, hw = 0.5, 1.78
    for s in (-1, 1):
        N = Frame(P(-a + pa, s * hw), P(a - pa, s * hw), P(0, s * 4), Y)
        N.wall("rc_render", 0, N.W, -0.6, 4.4)
        X = lambda u: N.loc(P(u, s * hw))[0]
        if K.FAR:
            continue
        if s > 0:
            o = Op(X(0.2), 2.5, -0.6, 2.1, "round")
            N.pane("rc_brick_worn", Op(X(0.2), 2.6, -0.6, 2.1, "round"), -0.02)      # runs in behind its arch of brick: no white line between
            N.arch_band("rc_brick_red", o, 0.26, 0.05, foot=False)
            N.box("#17181a", X(0.2) - 0.3, X(0.2) + 0.3, 0.55, 1.0, 0.04)
        else:
            N.box("#17181a", X(2.9) - 0.5, X(2.9) + 0.5, -0.1, 2.15, 0.06)
            N.box("#b9b2a2", X(2.9) - 0.62, X(2.9) - 0.5, -0.1, 2.27, 0.08)
            N.box("#b9b2a2", X(2.9) + 0.5, X(2.9) + 0.62, -0.1, 2.27, 0.08)
            N.box("#1b1c1e", X(1.7) - 0.12, X(1.7) + 0.12, -0.2, 4.3, 0.2)
    for mt, z, order in (("#e6e3da", 4.35, 1), ("#e6e3da", 4.36, -1)):
        K.face(mt, [K.wpt(*p, Y + z) for p in [P(-a + pa, -hw), P(-a + pa, hw), P(a - pa, hw), P(a - pa, -hw)][::order]])
    # flanks: brown rubble; the open one patched low down with orange-red brick, a pipe, and the turret at the back
    for s in (-1, 1):
        S = Frame(P(-a, s * b), P(a, s * b), P(0, 0), Y)
        S.wall(RU, 0, S.W, -0.8, T)
        if s == -1 and not K.FAR:
            near = S.loc(P(-a, s * b))[0]
            d = 1 if near < 1 else -1
            X = lambda u: near + d * u
            for pts, mt in (([(0.5, -0.6), (6.4, -0.6), (6.4, 1.0), (5.2, 1.3), (4.6, 2.1), (3.0, 2.3), (2.2, 1.5), (0.5, 1.2)], "rc_brick_worn"),
                            ([(3.1, -0.6), (5.6, -0.6), (5.5, 0.6), (4.7, 1.2), (3.3, 1.0)], "rc_brick_or")):
                y = -0.02 if mt == "rc_brick_worn" else -0.035
                q = [(X(u), y, z) for u, z in pts]
                S.f(mt, q if d > 0 else q[::-1])
            S.quoins(AS, near, -0.2, T, d, 0.05, 0.6, 0.38, 0.36)
            S.pipe(X(6.9), 0.0, 7.0)
    F.quoins(AS, W if side > 0 else 0, -0.2, T, -side, 0.05, 0.5, 0.32, 0.36)
    # the turret: pale stone, round cornered, flat topped, a little higher than the stone floor
    g = Frame(P(a, -b), P(a, b), P(-a, 0), Y)
    c = P(a - 1.15, -b + 0.35)
    n, r0 = 14, 1.3
    ring = [(c[0] + r0 * math.cos(2 * math.pi * i / n), c[1] + r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    rg = K._ccw(ring)
    top = Y + T + 0.75
    for i in range(n):
        p, q = rg[i], rg[(i + 1) % n]
        for z0, z1, mt in ((Y - 0.8, Y + 1.5, "rc_brick_worn" if i % 5 == 1 else RU), (Y + 1.5, top - 0.2, RU), (top - 0.2, top, AS)):
            K.face(mt, [K.wpt(*p, z0), K.wpt(*q, z0), K.wpt(*q, z1), K.wpt(*p, z1)])
    K.face("#8f8570", [K.wpt(*p, top) for p in rg])
    # the timber house
    J1, J2, E, RISE, WB, OK = 0.38, 0.36, 7.25, 3.45, "sx_brown", "#5e4737"
    CM = "#d9cdb0"
    bx = b + 0.12
    lo = [P(-a - J1, -bx), P(-a - J1, b), P(a + 0.04, b), P(a + 0.04, -bx)]
    body(WB, lo, Y + T, Y + E, skip=[(lo[0], lo[1]), (lo[2], lo[3])])
    H, Hb = Frame(lo[0], lo[1], P(a, 0), Y), Frame(lo[2], lo[3], P(-a, 0), Y)
    w = H.W

    def curved(G, z, j):                                             # pale cream curved underside of a step
        if K.FAR:
            return
        k = 4
        q = [(-j * (1 - math.cos(math.pi / 2 * i / k)), z - 0.34 * (1 - math.sin(math.pi / 2 * i / k))) for i in range(k + 1)]
        for (y0, z0), (y1, z1) in zip(q, q[1:]):
            G.f(CM, [(0, y0, z0), (G.W, y0, z0), (G.W, y1, z1), (0, y1, z1)])
    curved(Frame(P(-a, -bx), P(-a, b), P(a, 0), Y), T, J1)
    curved(H, E, J2)
    sy = lambda q: q if side > 0 else w - q                          # measured from the tea house side toward the open flank
    ops = [Op(w * 0.28, 1.0, 5.2, 1.4), Op(w * 0.72, 1.0, 5.2, 1.4)]
    H.wall(WB, 0, w, T, E, ops, t=0.1)
    U = Frame(back(H, 0, -J2), back(H, w, -J2), P(a, 0), Y)
    g1 = Op(w / 2 - 0.45, 0.95, E + 0.8, 1.2)                         # one window in the gable, a little left of its point
    Hb.wall(WB, 0, w, T, E, [Op(w / 2, 1.05, 5.15, 1.45)], t=0.1)
    g2 = Op(w / 2, 1.0, E + 0.7, 1.15)
    U.f(WB, [(0, 0, E), (w, 0, E), (w / 2, 0, E + RISE)])
    Hb.f(WB, [(0, 0, E), (w, 0, E), (w / 2, 0, E + RISE)])
    for s in (0.0, w):                                               # cheeks of the stepped-out gable
        q = [(s, 0, E - 0.02), (s, J2, E - 0.02), (s, J2, E + 0.02), (s, 0, E + 0.02)]
        U.f(OK, q)
        U.f(OK, q[::-1])
    for G, o, fl in ((H, ops[0], 1), (H, ops[1], 1), (Hb, Op(w / 2, 1.05, 5.15, 1.45), 1)):
        G.sash(o, WHITE, 2, 3, WHITE, t=0.1)
        G.frame(Op(o.cx, o.w + 0.22, o.z0 - 0.05, o.h + 0.16), WHITE, -0.005, 0.11, 0.05)
        G.flowers(o.x0 - 0.05, o.x1 + 0.05, o.z0 - 0.08, 0.1)
    for G, o in ((U, g1), (Hb, g2)):
        if not K.FAR:
            G.rect(("rc_glass", "#ffb060"), o.x0, o.x1, o.z0, o.z1, -0.02)
        else:
            G.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.04)
        G.frame(o, WHITE, -0.02, 0.09, 0.05)
        G.bars(o, WHITE, -0.02, 2, 3)
    SD = Frame(lo[0], lo[3], P(0, 0), Y)                              # small white window in the boards of the open flank
    near = SD.loc(lo[0])[0]
    o = Op(near + (2.9 if near < 1 else -2.9), 0.62, 5.5, 0.85)
    if not K.FAR:
        SD.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
        SD.frame(o, WHITE, -0.02, 0.08, 0.05)
        SD.bars(o, WHITE, -0.02, 1, 1)
    q = quad(H, [P(-a - J1 - J2, -bx), P(-a - J1 - J2, b), P(a + 0.04, b), P(a + 0.04, -bx)])
    roof("rc_tile", None, q, Y + E, RISE, "y", 0.3)
    for G in (U, Hb):
        for s in (-1, 1):
            G.beam(OK, (w / 2 + s * (w / 2 + 0.27), -0.3, E - 0.2), (w / 2, -0.3, E + RISE - 0.02), 0.2, 0.05, always=True)
    for x in (0.0, w):
        H.box(OK, x - 0.08, x + 0.08, T, E, 0.04, 0.08)
    H.box(OK, 0, w, T - 0.03, T + 0.13, 0.05)
    U.box(OK, 0, w, E - 0.03, E + 0.12, 0.05)
    Hb.box(OK, 0, w, T - 0.03, T + 0.13, 0.05)
    lx = m + side * 2.35
    F.lantern(lx, 3.35, 0.8, 1.15)
    F.box("#a79b7e", lx + side * 0.75 - 0.45, lx + side * 0.75 + 0.45, 1.5, 2.3, 0.1)
    # narrow white-framed light left of the arch behind; the tall red stack on the right slope, seen from behind
    if not K.FAR:
        n1 = Op(m - 2.75, 0.42, 2.0, 1.25)
        B.rect(("rc_glass", "#000000"), n1.x0, n1.x1, n1.z0, n1.z1, -0.08)
        B.frame(n1, WHITE, -0.08, 0.08, 0.05)
    Hb.chimney("rc_brick_red", w * 0.8, 1.6, E + 0.8, E + 3.7, 0.75, 0.75, 1)


def curved_gables():      # two storeys of orange-red brick with two curved gables of different height; a white shopfront
    Y = 6.8
    R = [(-1830.5, 56.3), (-1818.7, 50.3), (-1822.8, 42.5), (-1834.8, 48.5), (-1832.9, 51.8)]
    F = Frame(R[1], R[2], R[3], Y)
    W, BR, WH = F.W, "rc_brick_red", "#eceae2"
    left = F.loc(R[1])[0]
    fl, fr = back(F, 0, 0), back(F, W, 0)
    body(BR, R, Y - 1.2, Y + 5.6, skip=[(R[1], R[2])], cap="#5a4a40")
    # shopfront: brick base, two big small-paned windows, two doors in a recess at the right
    a, b = Op(1.45, 2.4, 0.95, 1.95), Op(4.3, 2.35, 0.95, 1.95)
    lob = Op(W - 1.5, 2.35, 0.02, 2.65)
    F.wall("rc_brick_worn", 0, lob.x0, -0.6, 0.95)
    F.wall("rc_brick_worn", lob.x1, W, -0.6, 0.95)
    F.wall("rc_brick_worn", lob.x0, lob.x1, -0.6, 0.03)
    F.wall(WH, 0, lob.x0, 0.95, 3.0, [a, b], t=0.14)
    F.wall(WH, lob.x1, W, 0.95, 3.0)
    F.wall(WH, lob.x0, lob.x1, 2.67, 3.0)
    if not K.FAR:
        for o in (a, b):
            F.display(o, 0.14, "#b9a88c", ["#8f4a3c", "#d8c48a", "#5a7f8c", "#e6e0d2", "#6f8a52", "#7a6a9a"], 0.7)
            F.frame(o, WH, 0.14, 0.08, 0.1)
            F.bars(o, WH, 0.14, 4, 0, 0.05, 0.08)
            F.box(WH, o.x0, o.x1, 1.95, 2.03, -0.04, 0.14, "FTB")
            for i in range(1, 11):
                F.rect("#6a6c6e", o.x0 + o.w * i / 11 - 0.008, o.x0 + o.w * i / 11 + 0.008, 2.03, 2.9, 0.12)
            for z in (2.25, 2.47, 2.69):
                F.rect("#6a6c6e", o.x0, o.x1, z - 0.008, z + 0.008, 0.12)
            F.box(WH, o.x0 - 0.05, o.x1 + 0.05, 0.87, 0.97, 0.1)
        x0, x1 = lob.x0, lob.x1
        F.f("#a5583c", [(x0, 0, 0.03), (x1, 0, 0.03), (x1, 0.8, 0.03), (x0, 0.8, 0.03)])
        F.f(BR, [(x1, 0.8, 0), (x1, 0, 0), (x1, 0, 2.67), (x1, 0.8, 2.67)])
        F.f(WH, [(x0, 0, 0), (x0, 0.8, 0), (x0, 0.8, 2.67), (x0, 0, 2.67)])
        F.f(WH, [(x0, 0.8, 2.67), (x1, 0.8, 2.67), (x1, 0, 2.67), (x0, 0, 2.67)])
        F.rect(WH, x0, x1, 0, 2.67, 0.8)
        F.door(Op(x0 + 0.62, 0.82, 0.03, 2.5), "#24346a", 0.78, glazed=0.6, light=0.45)
        F.door(Op(x1 - 0.62, 0.9, 0.03, 2.5), "#6a3420", 0.78, glazed=0.35, light=0.45)
    F.box(WH, 0, W, 2.95, 3.5, 0.2, always=True)
    F.box(WH, 0, W, 3.5, 3.6, 0.32, always=True)
    F.text("HOMEWARES", W * 0.3, 3.22, 0.22, 0.27, "#33468a", 3.4)
    # upper wall: four dark leaded windows, brick hoods, then the two gables
    z1 = 5.6
    ops = [Op(x, 0.95, 3.95, 1.4) for x in (1.1, 3.2, 5.55, 7.7)]
    F.wall(BR, 0, W, 3.6, z1, ops, t=0.12)
    for o in ops:
        light(F, o, "#2b2622", (0.5,), 3, 5, 0.12, None, 0.62)
    j = W * 0.47
    prof = []
    for (x0, x1, h) in ((0.0, j, 2.15), (j, W, 2.75)):               # hollow shoulders and a round top
        c, hw = (x0 + x1) / 2, (x1 - x0) / 2
        r = hw * 0.55
        sh = 0.42
        p = [(x0, z1 + sh)]
        n = 5
        for k in range(n + 1):                                       # rising hollow
            t = math.pi / 2 * k / n
            p.append((x0 + (hw - r) * math.sin(t), z1 + sh + (h - sh - r * 0.8) * (1 - math.cos(t))))
        for k in range(1, 9):
            t = math.pi * k / 8
            p.append((c - r * math.cos(t), z1 + h - r * 0.8 + r * 0.8 * math.sin(t)))
        for k in range(n + 1):
            t = math.pi / 2 * (n - k) / n
            p.append((x1 - (hw - r) * math.sin(t), z1 + sh + (h - sh - r * 0.8) * (1 - math.cos(t))))
        # cut in upright slices: the outline is not convex
        p = [q for i, q in enumerate(p) if i == 0 or q[0] - p[i - 1][0] > 1e-3 or True]
        for q0, q1 in zip(p, p[1:]):
            if q1[0] - q0[0] > 1e-3:
                F.f(BR, [(q0[0], 0, z1), (q1[0], 0, z1), (q1[0], 0, q1[1]), (q0[0], 0, q0[1])])
                F.f(BR, [(q1[0], 0.3, z1), (q0[0], 0.3, z1), (q0[0], 0.3, q0[1]), (q1[0], 0.3, q1[1])])
            F.f("#8f4a34", [(q0[0], -0.06, q0[1] + 0.02), (q1[0], -0.06, q1[1] + 0.02), (q1[0], 0.34, q1[1] + 0.02), (q0[0], 0.34, q0[1] + 0.02)])
            if not K.FAR and q1[0] - q0[0] > 1e-3:
                F.f("rc_brick_rb", [(q0[0], -0.06, q0[1] - 0.12), (q1[0], -0.06, q1[1] - 0.12), (q1[0], -0.06, q1[1] + 0.02), (q0[0], -0.06, q0[1] + 0.02)])
        prof.append((c, h))
        o = Op(c, 0.95, z1 + h * 0.42 - 0.1, 0.72)
        if K.FAR:
            F.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.03)
        else:
            F.rect(("rc_glass", "#ffb060"), o.x0, o.x1, o.z0, o.z1, -0.02)
            F.frame(o, "#2b2622", -0.02, 0.06, 0.04)
            F.bars(o, "#2b2622", -0.02, 5, 3, 0.02, 0.012)
        roof("rc_tile", BR, quad(F, [back(F, x0, 0.3), back(F, x1, 0.3), back(F, x1, 12.0), back(F, x0, 12.0)]), Y + z1, h * 0.72, "y", 0.02)
    for x0, x1 in ((0.5, 3.8), (4.9, 8.4)):
        F.box("rc_brick_rb", x0, x1, 5.52, 5.62, 0.09)
    F.pipe(j, 3.6, z1 + 0.4)
    F.pipe(0.1, 3.6, z1 + 0.3)
    F.chimney(BR, W - 0.4, 1.4, 5.0, 10.4, 0.8, 0.9, 1)
    F.chimney(BR, j - 0.4, 3.4, 6.0, 8.5, 1.2, 0.7, 3)


def tea_house():     # B178: small black and white gabled house, jettied over a dark shop
    Y = 6.7
    R = [(-1826.0, 37.1), (-1822.8, 42.5), (-1834.8, 48.5), (-1836.6, 44.2), (-1833.0, 41.6)]
    F = Frame(R[0], R[1], R[2], Y)
    PL, OAK = "rc_render", "#1e1c1b"
    W, z1, E, J, RISE = F.W, 2.75, 5.45, 0.5, 3.7
    body("rc_brick_br", R, Y - 1.2, Y + z1, skip=[(R[0], R[1])])
    q = quad(F, [back(F, 0.05, -J), back(F, W - 0.05, -J), R[2], (-1836.2, 44.9)])
    body(PL, q, Y + z1, Y + E, skip=[(q[0], q[1])])
    roof("rc_tile", None, q, Y + E, RISE, "y", 0.32, rear=PL)
    F.f(OAK, [(0.05, 0, z1), (W - 0.05, 0, z1), (W - 0.05, -J, z1), (0.05, -J, z1)])
    F.shopfront(0, W, z1, "#1a1b1d", "#1a1b1d", [("w", 2.6), ("d", 0.95), ("w", 1.4)], "", fh=0.18, riser=0.5, trim="#2a2c2f", back="#6a5238", mull=3, lights=0,
                goods=["#e2c878", "#d8b060", "#c89a4a", "#efe0b0", "#6a8a4c"])
    U = Frame(q[0], q[1], q[2], Y)
    w = U.W
    ops = [Op(w * 0.3, 0.95, 3.65, 1.35), Op(w * 0.68, 0.95, 3.65, 1.35)]
    U.wall(PL, 0, w, z1, E, ops, t=0.08)
    U.f(PL, [(0, 0, E), (w, 0, E), (w / 2, 0, E + RISE)])
    for o in ops:
        U.sash(o, WHITE, 2, 3, None, t=0.08)
        U.frame(Op(o.cx, o.w + 0.2, o.z0 - 0.08, o.h + 0.18), WHITE, -0.005, 0.1, 0.05)
        U.flowers(o.x0, o.x1, o.z0 - 0.05, 0.08)
    g = Op(w / 2, 0.8, E + 0.75, 1.35)
    if not K.FAR:
        U.rect(("rc_glass", "#ffb060"), g.x0, g.x1, g.z0, g.z1, -0.02)
        U.frame(g, WHITE, -0.02, 0.08, 0.05)
        U.bars(g, WHITE, -0.02, 1, 3)
    bar = lambda x0, z0, x1, z1_, t=0.15: U.beam(OAK, (x0, -0.02, z0), (x1, -0.02, z1_), t, 0.07, always=t > 0.18)
    bar(0, z1 + 0.1, w, z1 + 0.1, 0.24)
    bar(0, 3.35, w, 3.35, 0.13)
    bar(0, E, w, E, 0.2)
    for x in (0.08, w * 0.5, w - 0.08):
        bar(x, z1, x, E, 0.17)
    for x0, x1 in ((0.15, 0.7), (w - 0.15, w - 0.7), (w * 0.5 + 0.05, w * 0.5 + 0.3)):   # curved-looking braces
        bar(x0, E - 0.1, x1, 3.4, 0.13)
    hz = E + RISE
    at = lambda z: (z - E) / RISE * w / 2
    for z in (E + 0.65, E + 2.2):
        bar(at(z), z, w - at(z), z, 0.13)
    for s in (-1, 1):
        c = w / 2
        bar(c + s * 0.95, E, c + s * 0.95, E + RISE * (1 - 0.95 / c), 0.13)
        bar(c + s * 2.3, E + 0.1, c + s * 1.0, E + 1.75, 0.12)
        U.beam(OAK, (c + s * (c + 0.28), -0.33, E - 0.25), (c, -0.33, hz), 0.22, 0.06, always=True)
    for s, G in ((0, 0),):                                        # framed return by the gate
        T = Frame(q[1], q[2], q[0], Y)
        T.box(OAK, 0, T.W, z1, z1 + 0.22, 0.03)
    U.hanging(w * 0.93, 5.3, 0.3, 0.95, 0.95, "#eceae2", "TEA HOUSE", "#4a5a48", 0.2, "#c9c6bc", scroll=False)
    F.chimney("rc_brick_red", W * 0.5, 8.5, E + 1.8, E + RISE + 1.4, 0.8, 0.8, 3)


def drapers():       # B177: three floors of brown brick with a dormered roof, its flank over the low shop
    Y = 6.9
    R = [(-1814.3, 60.6), (-1813.5, 60.1), (-1815.3, 56.7), (-1817.0, 53.5), (-1818.7, 50.3), (-1830.5, 56.3), (-1833.3, 57.7), (-1831.7, 60.6),
         (-1831.3, 62.1), (-1828.6, 60.9), (-1827.7, 62.7), (-1826.1, 66.1), (-1824.0, 65.1)]
    F = Frame(R[1], R[4], R[5], Y)
    BR, W, E = "rc_brick_br", F.W, 8.7
    body(BR, R, Y - 1.4, Y + E, skip=[(R[1], R[2]), (R[2], R[3]), (R[3], R[4])])
    q = quad(F, [R[1], R[4], (-1827.4, 54.7), R[12]])
    roof("rc_tile", "rc_render", q, Y + E, 3.3, "x", 0.15)
    right = F.loc(R[4])[0] > 1
    F.shopfront(0, W / 2, 3.45, "#26332c", "#26332c", [("w", 2.0), ("d", 1.0), ("w", 1.6)], "DRAPERS", "#dccb94", size=0.3, back="#a89a88")
    F.shopfront(W / 2, W, 3.45, "#e2ddd0", "#4a2a30", [("w", 1.6), ("d", 1.0), ("w", 2.0)], "HABERDASHERY", "#ead9a8", size=0.3, back="#b8a898")
    xs = [W * (i + 0.5) / 5 for i in range(5)]
    sashes(F, BR, 0, W, 3.45, E, [(4.15, 1.75, xs, 1.0, 1, 3), (6.7, 1.4, xs, 1.0, 1, 3)], head="rc_brick_rb")
    F.cornice(WHITE, 0, W, E - 0.25, [(0.14, 0.12), (0.34, 0.13)])
    for x in (W * 0.2, W * 0.5, W * 0.8):
        F.dormer(x, 1.1, E + 0.55, 1.35, 1.4)
    F.chimney("rc_brick_red", W - 0.5 if right else 0.5, 6.1, E + 1.8, E + 5.0, 0.8, 1.8, 4)
    F.lantern(W * (0.93 if right else 0.07), 4.7, 0.8)


def yard_house():         # College Yard: tall brown brick house, half its ground floor blue-grey, half white; the tea house's boarded back
    Y = 7.0
    A, B = (-1836.6, 44.2), (-1844.1, 50.1)
    R = [A, (-1841.8, 48.0), B, (-1838.9, 56.3), (-1837.5, 55.2), (-1836.3, 54.2), (-1834.4, 57.7), (-1831.8, 56.2), (-1833.9, 52.3), (-1832.9, 51.8), (-1834.8, 48.5)]
    F = Frame(A, B, (-1836.0, 53.0), Y)
    W, E, BR, BG, WH, BK = F.W, 9.4, "rc_brick_br", "#484d53", "#ece9e1", "#1c1d20"
    main = [R[0], R[1], R[2], R[3], R[4], R[5], R[8], R[9], R[10]]
    body(BR, main, Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2])], cap="#4a4d50")
    body(BR, [R[5], R[6], R[7], R[8]], Y - 1.2, Y + 6.0, cap="#4a4d50")
    roof("rc_tile", None, quad(F, [back(F, 0.2, 0.4), back(F, W - 0.2, 0.4), back(F, W - 0.6, 6.0), back(F, 0.6, 6.0)]), Y + E - 0.3, 1.5, "hip", 0.0)
    F.box("#7d766a", 0, W, E, E + 0.12, 0.08, 0.3, "FKLRTB", always=True)
    top = [Op(3.3, 1.15, 6.95, 1.75), Op(7.9, 1.15, 6.95, 1.75)]
    mid = [Op(3.3, 1.2, 4.15, 2.0), Op(7.9, 1.2, 4.15, 2.0)]
    F.wall(BR, 0, W, 3.35, E, top + mid)
    for o in top + mid:
        F.sash(o, WH, 2, 3, None)
        F.frame(Op(o.cx, o.w + 0.16, o.z0 - 0.05, o.h + 0.12), WH, -0.005, 0.08, 0.04)
    for o in mid:                                                  # black window boxes with small clipped plants
        F.box(BK, o.x0 - 0.12, o.x1 + 0.12, o.z0 - 0.42, o.z0 - 0.08, 0.32)
        if not K.FAR:
            F.box("#ece9e1", o.x0 - 0.02, o.x1 + 0.02, o.z0 - 0.3, o.z0 - 0.2, 0.33, 0.0, "F")
            for i in range(4):
                F.blob("#4f7440", o.x0 + 0.15 + 0.3 * i, -0.18, o.z0 - 0.02, 0.12)
    # ground floor, left to right: window with a shutter, grilled entry, black door | shuttered window, bowed window, door
    w1, en, bd = Op(1.0, 1.45, 0.62, 2.2), Op(2.75, 0.95, 0.02, 2.9), Op(4.05, 0.95, 0.02, 2.75)
    w2, w3, dr = Op(5.7, 1.3, 0.62, 2.15), Op(7.75, 1.7, 0.62, 2.15), Op(W - 0.48, 0.62, 0.02, 2.3)
    mx = 3.4
    F.wall(BG, 0, mx, -0.6, 3.05, [w1, en], t=0.14)
    F.wall(WH, mx, W, -0.6, 3.05, [bd, w2, w3, dr], t=0.14)
    F.box(BK, mx, W, -0.6, 0.22, 0.04)
    F.box(BG, 0, W, 3.0, 3.36, 0.16, always=True)
    F.box(BK, mx, W, 3.05, 3.3, 0.17)
    F.box("#8b8f92", 0, W, 3.36, 3.44, 0.34, always=True)
    for o, c, nx, nz in ((w1, WH, 2, 4), (w2, WH, 2, 3), (w3, WH, 3, 4)):
        light(F, o, c, (), nx, nz, 0.1, None, None)
    if not K.FAR:
        F.box("#5b636b", w1.x1 + 0.03, w1.x1 + 0.5, 0.55, 2.86, 0.07)
        for z0, z1 in ((0.7, 1.6), (1.75, 2.72)):
            F.box("#4d555d", w1.x1 + 0.1, w1.x1 + 0.43, z0, z1, 0.085, 0.0, "F")
        for x in (w2.x0 - 0.5, w2.x1 + 0.04):
            F.box(BK, x, x + 0.46, 0.55, 2.84, 0.07)
            F.box("#2b2d31", x + 0.07, x + 0.39, 0.7, 1.6, 0.085, 0.0, "F")
            F.box("#2b2d31", x + 0.07, x + 0.39, 1.75, 2.7, 0.085, 0.0, "F")
        F.rect("#141517", en.x0, en.x1, 0, 2.95, 0.5)
        for i in range(6):
            x = en.x0 + en.w * (i + 0.5) / 6
            F.box("#2a2c30", x - 0.02, x + 0.02, 0.02, 2.1, -0.1, 0.14, "FLR")
        F.box("#2a2c30", en.x0, en.x1, 2.1, 2.2, -0.08, 0.16, "FTB")
        for i in range(3):
            x = en.x0 + en.w * i / 3
            F.beam("#2a2c30", (x, 0.1, 2.2), (x + en.w / 3, 0.1, 2.9), 0.04, 0.03)
            F.beam("#2a2c30", (x, 0.1, 2.9), (x + en.w / 3, 0.1, 2.2), 0.04, 0.03)
        for x in (0.2, 2.2, mx - 0.12, 4.7, 6.85, W - 0.9):               # small brackets under the board
            F.box(BG if x < mx else WH, x - 0.06, x + 0.06, 2.6, 3.0, 0.14)
        for x in (0.35, 0.95, 1.55, 2.0):                             # barrels
            F.cyl("#5b4330", x, -0.42, -0.1, 0.42, 0.24, 0.29, 8, False)
            F.cyl("#5b4330", x, -0.42, 0.42, 0.88, 0.29, 0.24, 8, True)
            F.cyl("#26282a", x, -0.42, 0.2, 0.26, 0.285, 0.29, 8, False)
            F.cyl("#26282a", x, -0.42, 0.58, 0.64, 0.29, 0.285, 8, False)
    F.door(bd, BK, 0.14, light=0.4)
    F.door(dr, BK, 0.14, glazed=0.65)
    F.pipe(0.08, 0, E)
    F.pipe(W - 0.08, 3.4, E)
    F.lantern(5.7, 3.75, 0.5, 0.8)
    F.chimney(BR, 0.6, 3.2, E, E + 2.6, 0.9, 1.4, 3)
    F.chimney(BR, W - 0.7, 3.6, E, E + 2.2, 0.8, 0.9, 2)
    # the back of the tea house, on to the yard: blue-grey boards under a low mossy roof with one dormer
    T = Frame((-1833.0, 41.6), A, (-1829.0, 45.0), 6.75)
    w, c = T.W, "#4b5257"
    n = 14
    for i in range(1 if K.FAR else n):
        z0, z1 = (2.35, 4.6) if K.FAR else (2.35 + 2.25 * i / n, 2.35 + 2.25 * (i + 1) / n)
        T.box(c, 0, w, z0, z1, 0.1 if i % 2 else 0.085, 0.0, "FLRB", always=True)
    T.f("#5d5a43", [(-0.05, -0.3, 4.5), (w + 0.05, -0.3, 4.5), (w + 0.05, 0.35, 5.75), (-0.05, 0.35, 5.75)])
    T.f("#4d4a3a", [(-0.05, 0.35, 5.75), (w + 0.05, 0.35, 5.75), (w + 0.05, -0.3, 4.44), (-0.05, -0.3, 4.44)])
    o, d = Op(2.75, 2.1, 0.85, 1.35), Op(1.05, 0.8, 0.02, 2.05)
    T.wall(c, 0, w, -0.6, 2.35, [o, d], y=-0.2, t=0.12)
    T.box("#3d4348", 0, w, 2.3, 2.5, 0.24)
    light(T, o, "#2b333b", (), 5, 3, -0.1, None, None)
    T.door(d, "#3d4348", -0.1)
    T.box("#e6e4da", 3.3, 4.0, 3.1, 4.0, 0.14)                      # blank pale board

# ------------------------------------------------------------------------------ pieces of the open space, each about its own origin

def pier():               # smooth buff square pier, its cap no wider than itself
    F = Frame((-0.33, 0.33), (0.33, 0.33), (0, -1), 0.0)
    F.box("sx_buff", 0, 0.66, -0.6, 2.2, 0.0, 0.66, "FKLR", always=True)
    F.box("sx_buff2", 0, 0.66, 2.2, 2.55, 0.0, 0.66, "FKLR", always=True)      # darkening toward the weathered head
    F.box("#57514a", 0, 0.66, 2.55, 3.1, 0.0, 0.66, "FKLRT", always=True)
    for zz in (0.7, 1.45, 2.2):
        F.box("#a8946f", -0.004, 0.664, zz, zz + 0.014, 0.004, 0.664, "FKLR")


def finger_post():        # a black cast post with three pointed arms
    F = Frame((-0.5, 0.0), (0.5, 0.0), (0, -1), 0.0)
    c = 0.5
    F.cyl(IRON, c, 0, -0.4, 0.28, 0.13, 0.12, 10, always=True)
    F.cyl(IRON, c, 0, 0.28, 0.9, 0.085, 0.075, 10)
    F.cyl(IRON, c, 0, 0.9, 0.98, 0.1, 0.1, 10)
    F.cyl(IRON, c, 0, 0.98, 3.0, 0.05, 0.045, 8, always=True)
    F.blob(IRON, c, 0, 3.08, 0.09)
    for sg, z in ((1, 2.72), (-1, 2.5)):
        a, b, h = c + sg * 0.05, c + sg * 0.98, 0.17
        q = [(a, z), (b, z), (b + sg * 0.09, z + h / 2), (b, z + h), (a, z + h)]
        if sg < 0:
            q = q[::-1]
        F.f("#1d1f22", [(x, -0.02, w) for x, w in q])
        F.f("#1d1f22", [(x, 0.02, w) for x, w in q[::-1]])
        for p0, p1 in zip(q, q[1:] + q[:1]):
            F.f("#33363a", [(p1[0], -0.02, p1[1]), (p0[0], -0.02, p0[1]), (p0[0], 0.02, p0[1]), (p1[0], 0.02, p1[1])])


def pier_wall():          # low wall between two piers, two metres long, to be stretched
    F = Frame((-1.0, 0.2), (1.0, 0.2), (0, -1), 0.0)
    F.box("sx_buff", 0, 2.0, -0.6, 0.72, 0.0, 0.4, "FK", always=True)
    F.box("sx_buff2", 0, 2.0, 0.72, 0.85, 0.05, 0.45, "FKT", always=True)
    F.box("#a8946f", 0, 2.0, 0.34, 0.352, 0.004, 0.404, "FK")


GROUPS = {
    "sx_george": ((-1845.0, -30.0), [lantern_vaults, antiques2, stone_cafe, navy_house]),
    "sx_balcony": ((-1838.0, -16.0), [bay_house, balcony_house, low_restaurant]),
    "sx_no36": ((-1870.0, -35.0), [no36b, florist2, bank2, arches2]),
    "sx_boards": ((-1855.0, -15.0), [cider_house2, gift_shop2, orange_house]),
    "sx_pubs": ((-1842.0, 12.0), [jolly_knight2, kings_head2]),
    "sx_row": ((-1820.0, 15.0), [cellar_bar, wine_shop2, fishmonger2, coffee_house2]),
    "sx_gate": ((-1828.0, 42.0), [gate2, tea_house, curved_gables, drapers, yard_house]),
    "sx_pier": ((0.0, 0.0), [pier]),
    "sx_pierwall": ((0.0, 0.0), [pier_wall]),
    "sx_finger": ((0.0, 0.0), [finger_post]),
}


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log, data = [], {}
    jp = os.path.join(HERE, "lm_sv_w2_lower.json")
    if os.path.exists(jp):
        data = json.load(open(jp))
    try:
        for g, (org, fns) in GROUPS.items():
            if want and g not in want:
                continue
            for far in ((False,) if g.startswith(("sx_pier", "sx_finger")) else (False, True)):
                K.FAR = far
                K.reset(org)
                for fn in fns:
                    n = K.tris()
                    K.REAR = None
                    fn()
                    log.append("  %s%s: %d" % (fn.__name__, " far" if far else "", K.tris() - n))
                if not far:
                    data[g] = {"origin": org, "signs": list(K.SIGNS), "lamps": list(K.LAMPS)}
                nm = g + ("_far" if far else "")
                log.append(K.export(os.path.join(MODELS, nm + ".glb"), nm))
        json.dump(data, open(jp, "w"), indent=0)
        log.append("DONE")
    except Exception:
        log.append(traceback.format_exc())
        log.append("FAILED")
    open(os.path.join(HERE, "lm_sv_w2_lower.log"), "w").write("\n".join(log) + "\n")


main()
