# Rochester High Street from George Lane to College Yard: seven groups of buildings on their mapped outlines.
# Shapes, colours and heights were judged by eye from the owner's street pictures 08 to 12 (docs/ROCHESTER_REFS.md)
# and the LIDAR figures; no texture or lettering comes from a photograph, and today's shops have trade words only.
#
# Run: blender-launcher.exe --background --python <abs>/tools/blender/rc_east.py [-- group group ...]
# Writes assets/models/rc_<group>.glb and rc_<group>_far.glb, tools/blender/rc_east.json (lettering and lantern
# positions for scripts/lm_roch_c.gd) and tools/blender/rc_east.log (triangle counts for every building).
import bpy, json, math, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import rc_kit as K
importlib.reload(K)
from rc_kit import Frame, Op, body, roof

MODELS = os.path.join(os.path.dirname(os.path.dirname(HERE)), "assets", "models")
WHITE, STONE, IRON, GOLD = "#ecebe4", "#d9d2bf", "#1b1c1e", "#b8944e"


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


def blocked(F, mat, cells, bands=(), sill=STONE):
    """A blank side wall: windows long since bricked up (cells = [(centre, sill height, width, height)]) and string courses."""
    for x, z, w, h in cells:
        F.rect(mat, x - w / 2, x + w / 2, z, z + h, -0.015)
        F.rect("rc_brick_rb", x - w / 2 - 0.12, x + w / 2 + 0.12, z + h, z + h + 0.26, -0.022)
        F.box(sill, x - w / 2 - 0.1, x + w / 2 + 0.1, z - 0.13, z, 0.08)
    for z in bands:
        F.box("rc_brick_rb", 0, F.W, z, z + 0.16, 0.05)


# ------------------------------------------------------------------------------ corner of George Lane

def vaults():        # B43: red-brown corner pub over a dark teal front, a tall arched window in a cream surround
    Y = 7.65
    R = [(-1852.0, -34.9), (-1857.2, -44.1), (-1834.3, -58.6), (-1829.1, -49.7)]
    BR, TEAL = "rc_brick_rb", "#1b3440"
    F, S = Frame(R[0], R[1], R[2], Y), Frame(R[1], R[2], R[0], Y - 0.25)
    E = 10.3
    body(BR, R, Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2])])
    roof("ch_slate", BR, quad(F, R), Y + E, 3.3, "hip", 0.2)
    W = F.W
    F.shopfront(0, W, 4.0, TEAL, TEAL, [("w", 1.7), ("w", 1.7), ("d", 1.1), ("w", 1.5), ("w", 1.5)], "THE LANTERN VAULTS", "#d9b45c",
                fh=0.62, size=0.34, back="#5b3324", goods=["#c2542a", "#d8772f", "#a83a26", "#e0a040", "#7a3a24"], trim="#24424f", cornice="#101c22")
    # first floor: one great arched window between brick piers, then two sashes; three sashes above
    big = Op(4.35, 1.5, 5.0, 2.35, "round")
    sm = [Op(7.6, 0.95, 5.2, 1.75), Op(9.5, 0.95, 5.2, 1.75)]
    up = [Op(1.5, 0.95, 5.2, 1.75)]
    top = [Op(x, 0.95, 8.25, 1.35) for x in (1.5, 7.6, 9.5)]
    F.wall(BR, 0, W, 4.0, E, [big] + sm + up + top)
    F.sash(big, "#e9e2cc", 1, 3, None, lit=True)
    for o in sm + up + top:
        F.sash(o)
    cream = "#cfc098"
    F.arch_band(cream, big, 0.26, 0.12, foot=False)
    for e in (-1, 1):                                       # flat pilasters, caps and a bracketed sill
        x = big.cx + e * 0.98
        F.box(cream, x - 0.17, x + 0.17, 5.0, 7.35, 0.13)
        F.box(cream, x - 0.24, x + 0.24, 7.2, 7.42, 0.2)
        F.box(cream, x - 0.12, x + 0.12, 4.45, 4.8, 0.2)
    F.box(cream, big.cx - 1.3, big.cx + 1.3, 4.8, 5.0, 0.28)
    F.box(cream, big.cx - 0.14, big.cx + 0.14, 8.05, 8.6, 0.2)
    F.cornice(STONE, 0, W, E - 0.35, [(0.1, 0.15), (0.24, 0.2)])
    F.pipe(6.35, 4.1, E - 0.5)
    F.hanging(6.0, 6.55, 0.5, 1.0, 1.35, "#1f3b34", "LANTERN VAULTS", size=0.15,
              art=[("#c98f2e", 0.33, 0.46, 0.14, 12), ("#7a3524", 0.24, 0.36, 0.12, 12), ("#e8c878", 0.1, 0.18, 0.12, 6)])
    F.lantern(8.6, 4.75, 0.7)
    # George Lane side: the pub front turns the corner, then plain brick with a few sashes
    SW = S.W
    near = SW - 4.6                                         # the corner is at the right-hand end seen from the lane
    S.shopfront(near, SW, 4.15, TEAL, TEAL, [("w", 1.3), ("w", 1.3)], "THE LANTERN VAULTS", "#d9b45c", fh=0.62, size=0.3,
                back="#5b3324", goods=["#c2542a", "#d8772f", "#a83a26"], trim="#24424f", cornice="#101c22")
    S.wall(BR, near, SW, 4.15, E + 0.25)
    S.box(STONE, near, SW, 6.9, 7.1, 0.06)
    S.box(WHITE, SW - 3.4, SW - 1.7, 5.35, 5.72, 0.04)      # the lane's name plate
    S.box("#1b1c1e", SW - 3.34, SW - 1.76, 5.39, 5.68, 0.05)
    S.text("GEORGE LANE", SW - 2.55, 5.53, 0.06, 0.17, "#f0eee6", 1.4)
    xs = [near - 2.5 - i * 3.4 for i in range(6)]
    sashes(S, BR, 0, near, -0.8, E + 0.25, [(1.3, 1.7, xs, 1.0, 1, 3), (4.9, 1.7, xs, 1.0, 1, 3), (8.0, 1.4, xs, 1.0, 1, 1)])
    S.cornice(STONE, 0, SW, E - 0.1, [(0.1, 0.15), (0.24, 0.2)])
    S.chimney(BR, 9.0, 1.2, E + 0.2, E + 4.0, 1.5, 0.7, 4)
    S.chimney(BR, 19.0, 1.2, E + 0.2, E + 3.8, 1.2, 0.7, 3)


def antiques():      # B44: warm brick over a blue shopfront
    Y = 7.5
    R = [(-1846.1, -28.6), (-1847.9, -27.5), (-1852.0, -34.9), (-1829.1, -49.7), (-1824.5, -42.5)]
    BR = "rc_brick_or"
    F = Frame(R[1], R[2], R[3], Y)
    E = 11.3
    body(BR, R, Y - 1.2, Y + E, skip=[(R[1], R[2])])
    roof("ch_slate", BR, quad(F, [R[1], R[2], R[3], R[4]]), Y + E, 3.6, "mansard")
    W = F.W
    F.shopfront(0, W, 3.75, "#27375f", "#2c4793", [("w", 2.2), ("d", 1.0), ("w", 2.2), ("w", 1.4)], "ANTIQUES & CURIOS", "#e6cf86", size=0.3, back="#c9b79a")
    xs = (1.35, 4.2, 7.05)
    sashes(F, BR, 0, W, 3.75, E, [(4.65, 1.95, xs, 1.05, 1, 3), (7.85, 1.75, xs, 1.05, 1, 3)], head="rc_brick_rb")
    F.box(BR, 0, W, 7.1, 7.28, 0.06)
    F.cornice(STONE, 0, W, E - 0.4, [(0.1, 0.12), (0.2, 0.12), (0.34, 0.16)])
    F.box(BR, 0, W, E, E + 0.55, 0.04, 0.25, "FKLRT", always=True)
    F.pipe(W - 0.2, 0.2, E - 0.5)
    F.chimney(BR, 0.7, 2.2, E, E + 4.4, 0.7, 1.4, 4)


def gap_row():       # the unmapped gap: carved stone arch set back, ochre side wall, two house fronts
    Y = 7.45
    # 0.55 m behind the line between the neighbours' corners: there the fronts stood on the footpath, where the map has a gap
    S0, S1 = (-1847.43, -27.785), (-1841.13, -17.385)
    B0, B1 = (-1824.5, -42.5), (-1822.3, -29.3)
    F = Frame(S0, S1, B1, Y)
    W = F.W
    ST, SM = "rc_carved", "#ccb98a"
    a, b, set_ = 3.7, 7.4, 1.45
    # --- the stone front, two metres back from its neighbours
    G = Frame(back(F, 0, set_), back(F, a, set_), B1, Y)
    H = 11.0
    rr = lambda x, y: back(F, x, y)
    stone = [rr(0, set_), rr(a, set_), rr(a, 12.95), rr(0, 12.95)]
    body("rc_brick_br", stone, Y - 1, Y + H, skip=[(stone[0], stone[1])], cap="#4a4d50")
    arch = Op(a / 2, 1.9, 0.02, 3.0, "round")
    win = Op(a / 2, 1.5, 6.6, 1.9, "round")
    G.wall(ST, 0, a, -0.6, H, [arch, win], t=0.55)
    G.door(arch, "#3a2a20", 0.55, glazed=0.0, leaves=2)
    G.sash(win, "#d9ceb0", 1, 2, SM, t=0.55, lit=True)
    G.arch_band(SM, arch, 0.18, 0.1, foot=False)
    G.arch_band(SM, arch, 0.34, 0.05, foot=False)
    G.arch_band(SM, win, 0.24, 0.12)
    G.box(SM, a / 2 - 0.17, a / 2 + 0.17, 3.85, 4.55, 0.2)
    for e in (-1, 1):                                       # polished red-brown columns with carved caps
        x = a / 2 + e * 1.45
        G.box("#6e5a4c", x - 0.32, x + 0.32, -0.4, 0.75, 0.62)
        G.box(SM, x - 0.3, x + 0.3, 0.75, 0.95, 0.58)
        G.cyl("rc_marble", x, -0.3, 0.95, 3.75, 0.21, 0.19, 12)
        G.cyl(SM, x, -0.3, 3.75, 4.25, 0.2, 0.32, 8)
        G.box(SM, x - 0.33, x + 0.33, 4.25, 4.42, 0.63)
        G.box(ST, x - 0.24, x + 0.24, 5.9, 9.3, 0.14)
        G.box(SM, x - 0.3, x + 0.3, 9.2, 9.4, 0.2)
    G.cornice(SM, 0, a, 4.62, [(0.66, 0.3), (0.62, 0.45), (0.8, 0.18)], ret=False)
    G.dentils(SM, 0, a, 5.2, 0.74, 0.14, 0.14, 0.32)
    G.box(SM, 0.35, a - 0.35, 0.95 + 1.6, 0.95 + 1.62, 0.02)
    G.cornice(SM, 0, a, 9.5, [(0.2, 0.2), (0.4, 0.2)], ret=False)
    ped = Op(a / 2, a - 0.1, 9.9, 0.25, "seg", 0.95)        # curved pediment over the top
    G.f(ST, [(ped.x0, -0.12, 9.9), (ped.x1, -0.12, 9.9)] + [(x, -0.12, z) for x, z in ped.curve()])
    if not K.FAR:
        G.arch_band(SM, ped, 0.18, 0.32, foot=False)
    # --- two house fronts on the street line; the first shows its ochre side to the stone front
    q1 = [rr(a, 0), rr(b, 0), rr(b, 8.95), rr(a, 8.95)]
    q2 = [rr(b, 0), rr(W, 0), rr(W, 8.95), rr(b, 8.95)]
    E1, E2 = 8.3, 9.3
    body("rc_brick_rb", q1, Y - 1, Y + E1, skip=[(q1[0], q1[1])], edges={(q1[0], q1[3]): "rc_ochre"})
    roof("ch_slate", "rc_ochre", q1, Y + E1, 2.7, "x")
    body("rc_brick_br", q2, Y - 1, Y + E2, skip=[(q2[0], q2[1])])
    roof("rc_tile", "rc_brick_br", q2, Y + E2, 2.6, "x")
    rear = [rr(0, 12.95), rr(a, 12.95), rr(a, 8.95), rr(W, 8.95), B1, B0]
    body("rc_brick_br", rear, Y - 1.4, Y + 5.6, cap="#4a4d50")
    NAVY = "#25313c"
    F.shopfront(a, b, 3.6, NAVY, "#3f5563", [("d", 0.9), ("w", 1.9)], "BOOKBINDER", "#e2dccb", size=0.26, trim="#1c252d", back="#b9ad98")
    F.box("#1c252d", a - 0.02, a + 0.26, 2.75, 3.75, 0.36)  # carved console at the fascia's end
    F.cyl("#1c252d", a + 0.12, -0.36, 2.85, 3.1, 0.13, n=8)
    F.cyl("#1c252d", a + 0.12, -0.38, 3.4, 3.65, 0.13, n=8)
    sashes(F, "rc_brick_rb", a, b, 3.6, E1, [(4.15, 1.75, (a + 0.95, b - 0.85), 0.95, 1, 3), (6.55, 1.25, (a + 0.95, b - 0.85), 0.95, 1, 1)])
    F.cornice(STONE, a, b, E1 - 0.25, [(0.12, 0.12), (0.25, 0.13)], ret=False)
    F.lantern(a + 0.35, 4.75, 0.8, 1.15)
    Sd = Frame(rr(a, 0), rr(a, set_), rr(b, 1.0), Y)        # the ochre side: downpipe and a stained foot
    Sd.pipe(1.5, 0.0, 5.4, "#4d4a34")
    CR = "#e8dfc4"
    F.shopfront(b, W, 3.55, CR, "#efe8d2", [("w", 1.7), ("d", 1.0), ("w", 1.4)], "TEA ROOMS", "#3c4a3a", size=0.28, trim="#d9ceae", back="#c9a878", dcol="#7a8a6c")
    xs = (b + 0.95, (b + W) / 2, W - 0.95)
    sashes(F, "rc_cream", b, W, 3.55, E2, [(4.2, 1.8, xs, 0.95, 1, 3), (6.85, 1.45, xs, 0.95, 1, 3)])
    F.cornice(WHITE, b, W, E2 - 0.3, [(0.12, 0.14), (0.3, 0.16)], ret=False)
    F.chimney("rc_brick_br", b, 4.6, E2 - 0.4, E2 + 4.0, 0.7, 1.5, 4)


# ------------------------------------------------------------------------------ castle side, No. 36 to the painted arches

def no36():          # B56: four floors of brown brick; a deep blue columned doorway and a white shopfront
    Y = 7.85
    R = [(-1883.4, -45.0), (-1884.5, -46.2), (-1874.3, -52.9), (-1869.7, -43.7), (-1868.9, -42.4), (-1877.7, -37.3), (-1878.5, -38.6),
         (-1880.5, -42.2), (-1881.5, -41.6)]
    BR, BL = "rc_brick_br", "#1a2a50"
    F = Frame(R[2], R[4], R[0], Y)
    E = 10.6
    front = [(R[2], R[3]), (R[3], R[4])]
    body(BR, R, Y - 1.2, Y + E, skip=front)
    roof("ch_slate", BR, quad(F, [R[4], R[2], R[1], R[5]]), Y + E, 2.6, "mansard")
    W = F.W
    # left (east): the doorway numbered 36
    d = Op(1.55, 1.35, 0.1, 2.65)
    F.wall(BL, 0, 3.1, -0.6, 4.15, [d], t=0.45)
    F.door(d, "#17284f", 0.45, light=0.45)
    for e in (-1, 1):
        x = d.cx + e * 1.05
        F.box(BL, x - 0.32, x + 0.32, -0.4, 3.0, 0.2)
        for r0, r1 in ((0.25, 1.0), (1.2, 2.0), (2.15, 2.85)):
            F.box("#22386a", x - 0.2, x + 0.2, r0, r1, 0.24, -0.2, "FLRT")
        F.box(BL, x - 0.36, x + 0.36, 3.0, 3.75, 0.45)      # consoles with round bosses
        for z in (3.2, 3.52):
            F.disc("#2c4478", x, z, 0.12, 0.12, 0.49, 12)
    seg = Op(d.cx, 1.46, 2.95, 0.12, "seg", 0.35)
    F.box(BL, d.cx - 0.75, d.cx + 0.75, 2.95, 3.75, 0.24)
    F.arch_band("#203563", seg, 0.06, 0.27, foot=False)
    F.text("36", d.cx, 3.36, 0.29, 0.34, "#c9b27a", 1.0)
    F.cornice(BL, 0, 3.1, 3.75, [(0.5, 0.14), (0.6, 0.14), (0.72, 0.12)])
    F.railing(0.1, 3.0, 4.15, 0.75, 0.62)
    for i in range(5):                                      # iron scrolls in the balcony front
        x = 0.45 + i * 0.55
        F.disc(IRON, x, 4.55, 0.14, 0.2, 0.645, 8, 0.02)
    F.box("#b7b2a4", d.x0 - 0.1, d.x1 + 0.1, -0.3, 0.1, 0.25)
    # right: white shopfront with big panes
    F.shopfront(3.1, W, 4.15, "#e9e8e4", "#f0efea", [("w", 2.9), ("d", 1.05), ("w", 2.9)], "SWEETS & ICES", "#b0468a", fh=0.55, size=0.34,
                trim="#dcdad2", back="#efe6e4", goods=["#e07aa8", "#f0c0d4", "#7ac0c8", "#f2e6a0", "#c85a8a", "#ffffff"], lights=0, mull=1)
    F.hanging(4.0, 3.95, 0.35, 0.8, 0.6, "#f2eff0", "SWEETS", "#b0468a", 0.16, "#d8d4d6", scroll=False)
    xs = [1.55 + i * (W - 3.1) / 3 for i in range(4)]
    sashes(F, BR, 0, W, 4.15, E, [(4.95, 2.0, xs, 1.1, 1, 3), (8.0, 1.65, xs, 1.1, 1, 3)], head="rc_brick_rb")
    F.box(STONE, 0, W, 7.4, 7.55, 0.06)
    F.cornice(WHITE, 0, W, E - 0.35, [(0.12, 0.12), (0.26, 0.12), (0.42, 0.14)])
    F.dentils(WHITE, 0, W, E - 0.35, 0.2, 0.14, 0.12, 0.36)
    for x in xs[1:3]:
        F.dormer(x, 0.25, E + 0.35, 1.25, 1.35)
    F.pipe(3.15, 4.2, E - 0.5)
    F.chimney(BR, 0.7, 2.5, E, E + 4.2, 0.7, 1.6, 4)
    F.chimney(BR, W - 0.7, 2.5, E, E + 4.0, 0.7, 1.4, 3)


def florist():       # B24: one storey, flat roofed, black front hung with flowers
    Y = 7.7
    R = [(-1866.9, -38.2), (-1866.5, -38.7), (-1868.9, -42.4), (-1877.7, -37.3), (-1879.6, -36.3), (-1882.1, -34.8), (-1879.2, -29.6),
         (-1877.5, -30.5), (-1870.5, -34.5), (-1871.2, -35.6)]
    F = Frame(R[1], R[2], R[4], Y)
    body("rc_brick_br", R, Y - 1.2, Y + 3.75, skip=[(R[1], R[2])], cap="#4a4d50")
    W = F.W
    F.shopfront(0, W, 3.75, "#17181a", "#1f1d1d", [("w", 1.0), ("w", 1.0), ("w", 1.0)], "FLORIST", "#e9e4da", fh=0.7, size=0.4, back="#d8c0c4", lights=0,
                goods=["#e8a0b4", "#d86a8c", "#f2dce0", "#7a9a5c", "#b48ac8", "#f0ece4"], trim="#222426")
    F.box("#8d9092", -0.02, W + 0.02, 3.75, 3.83, 0.36, 0.3)
    if not K.FAR:                                            # a garland along the fascia and down one side
        r = K.rng
        cols = ("#e8b8cc", "#b9a0d8", "#efe6ee", "#d88ab0", "#8a78c0", "#5d8248", "#4f7440")
        for i in range(84):
            x = 0.15 + (W - 0.3) * i / 83
            F.blob(r.choice(cols), x, -0.2 - r.uniform(0, 0.14), 2.76 + r.uniform(-0.15, 0.09), r.uniform(0.05, 0.11))
        for i in range(26):
            F.blob(r.choice(cols), W - 0.13 + r.uniform(-0.07, 0.07), -0.15, 0.8 + i * 0.075, r.uniform(0.05, 0.1))
        for i in range(9):                                   # wisteria hanging lower
            x = 0.4 + i * (W - 0.8) / 8
            for k in range(3):
                F.blob("#a896d4" if i % 3 else "#e6d6ea", x, -0.17, 2.66 - k * 0.12, 0.075 - k * 0.018)


def bank():          # B25: carved buff stone below, stone bays in red brick above, ochre side wall
    Y = 7.65
    R = [(-1885.6, -26.1), (-1879.2, -29.6), (-1877.5, -30.5), (-1870.5, -34.5), (-1871.2, -35.6), (-1866.9, -38.2), (-1862.5, -30.7),
         (-1872.0, -24.6), (-1871.3, -23.4), (-1882.4, -17.0), (-1885.1, -15.6), (-1886.8, -19.2), (-1883.1, -21.4)]
    ST, SM, RB = "rc_carved", "#cdbb90", "rc_brick_red"
    F = Frame(R[5], R[6], R[0], Y)
    W, E, D = F.W, 10.9, 9.6
    A = [R[5], R[6], R[7], (-1876.6, -32.4)]
    fr = [R[5], R[6], R[7], (-1870.5, -34.5), R[4]]
    body(RB, fr, Y - 1.2, Y + E, skip=[(R[5], R[6])], edges={(R[4], R[5]): "rc_ochre", (R[3], R[4]): "rc_ochre", (R[6], R[7]): "rc_brick_br"})
    rear = [R[0], R[1], R[2], R[3], R[7], R[8], R[9], R[10], R[11], R[12]]
    body("rc_brick_br", rear, Y - 1.4, Y + 6.2, cap="#4a4d50")
    q = quad(F, [R[5], R[6], R[7], (-1872.0, -35.4)])
    roof("ch_slate", RB, q, Y + E, 1.9, "hip", 0.0)
    # ground floor: five tall openings between half columns under an entablature
    n = 5
    ops = [Op((i + 0.5) * W / n, 1.02, 0.95 if i != 4 else 0.02, 2.35 if i != 4 else 3.28) for i in range(n)]
    F.wall(ST, 0, W, -0.6, 4.6, ops, t=0.3)
    for i, o in enumerate(ops):
        if i == 4:
            F.door(o, "#2c211b", 0.3, glazed=0.5, light=0.8)
        else:
            F.sash(o, "#26211e", 0, 1, SM, t=0.3, lit=True)
            F.box(SM, o.x0 - 0.06, o.x1 + 0.06, 0.25, 0.75, 0.05)
        F.box(SM, o.x0 - 0.1, o.x1 + 0.1, o.z1, o.z1 + 0.16, 0.12)
    for i in range(n + 1):
        x = min(max(i * W / n, 0.26), W - 0.26)
        F.box(SM, x - 0.26, x + 0.26, -0.5, 0.95, 0.24)
        F.cyl(SM, x, -0.02, 0.95, 3.2, 0.19, 0.17, 10, cap=False)
        F.cyl(SM, x, -0.04, 3.2, 3.55, 0.18, 0.3, 8)
        F.box(SM, x - 0.3, x + 0.3, 3.55, 3.72, 0.3)
    F.cornice(SM, 0, W, 3.85, [(0.16, 0.42), (0.3, 0.14), (0.46, 0.19)])
    F.dentils(SM, 0, W, 4.13, 0.4, 0.12, 0.12, 0.3)
    # two upper floors: brick with stone-dressed windows and a pair of canted stone bays
    cen = (2.45, 6.25)
    rest = [Op(x, 0.85, z, h) for x in (0.72, W / 2, W - 0.72) for z, h in ((5.3, 1.9), (8.1, 1.6))]
    F.wall(RB, 0, W, 4.6, E, rest)
    for o in rest:
        F.sash(o, "#2a2522", 0, 1, SM)
        F.box(SM, o.x0 - 0.22, o.x0, o.z0 - 0.1, o.z1 + 0.05, 0.07, 0.0, "FLR")
        F.box(SM, o.x1, o.x1 + 0.22, o.z0 - 0.1, o.z1 + 0.05, 0.07, 0.0, "FLR")
        F.box(SM, o.x0 - 0.3, o.x1 + 0.3, o.z1, o.z1 + 0.32, 0.12)
        F.box(SM, o.x0 - 0.3, o.x1 + 0.3, o.z0 - 0.35, o.z0 - 0.1, 0.1)
    for c in cen:
        w0, w1, out = 1.0, 0.62, 0.75                        # half widths at the wall and at the face
        pts = [(c - w0, 0), (c - w1, -out), (c + w1, -out), (c + w0, 0)]
        if K.FAR:
            F.box(ST, c - w0, c + w0, 4.8, 9.9, out * 0.7)
            for z in (5.5, 8.2):
                F.rect(("rc_glass", "#000000"), c - 0.5, c + 0.5, z, z + 1.5, -out * 0.7 - 0.03)
            continue
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            g0, g1 = back(F, x0, y0), back(F, x1, y1)
            B = Frame(g0, g1, back(F, c, 2), Y)
            w = B.W
            o = [Op(w / 2, w - 0.42, 5.35, 1.8), Op(w / 2, w - 0.42, 8.15, 1.4)]
            B.wall(ST, 0, w, 4.8, 9.9, o, t=0.1)
            for v in o:
                B.sash(v, "#2a2522", 0, 1, None, t=0.1)
                B.box(SM, v.x0 - 0.05, v.x1 + 0.05, v.z0 - 0.14, v.z0, 0.07)
            for z, h, u in ((4.8, 0.22, 0.1), (7.35, 0.2, 0.09), (7.62, 0.12, 0.05), (9.7, 0.22, 0.14)):
                B.box(SM, -0.03, w + 0.03, z, z + h, u)
        F.f("#4a4d50", [(x, y, 9.92) for x, y in pts])
        F.f(SM, [(x, y, 4.8) for x, y in pts][::-1])
        F.f(SM, [(pts[0][0] + 0.2, 0, 4.62), (c, -0.1, 4.45), (pts[1][0], pts[1][1], 4.8), (pts[0][0], 0, 4.8)])
        F.box(SM, c - 0.7, c + 0.7, 4.6, 4.8, 0.5)
        for i in range(5):                                   # little balustrade on top
            F.cyl(SM, c - 0.5 + i * 0.25, -out + 0.12, 9.92, 10.35, 0.05, n=5)
        F.box(SM, c - w1, c + w1, 10.35, 10.47, out, -out + 0.25, "FKLRTB")
    F.cornice(SM, 0, W, E - 0.45, [(0.14, 0.2), (0.34, 0.25)])
    F.dentils(SM, 0, W, E - 0.4, 0.28, 0.16, 0.14, 0.38)
    F.box(RB, 0, W, E, E + 0.75, 0.02, 0.28, "FKLRT", always=True)
    F.box(SM, -0.04, W + 0.04, E + 0.75, E + 0.92, 0.1, 0.34, "FKLRTB")
    for x in (0.3, W / 2, W - 0.3):
        F.box(SM, x - 0.24, x + 0.24, E, E + 1.0, 0.08, 0.3, "FKLRT")
        F.cyl(SM, x, 0.1, E + 1.0, E + 1.5, 0.2, 0.06, 6)
    F.chimney("rc_brick_red", W - 0.8, 4.6, E, E + 3.8, 0.8, 1.6, 4)
    F.lantern(W - 0.35, 4.0, 0.6)


def arches():        # B21: pale painted arches with a gilded fanlight; brick with iron balconies over
    Y = 7.6
    R = [(-1862.5, -30.7), (-1861.9, -31.0), (-1858.0, -24.3), (-1868.0, -18.0), (-1872.9, -15.1), (-1874.4, -16.9), (-1880.3, -13.3),
         (-1882.4, -17.0), (-1871.3, -23.4), (-1872.0, -24.6)]
    P, BR = "rc_pale", "rc_brick_rb"
    F = Frame(R[1], R[2], R[7], Y)
    E = 10.2
    fr = [R[0], R[1], R[2], R[3], R[8], R[9]]
    body(BR, fr, Y - 1.2, Y + E, skip=[(R[1], R[2])])
    body(BR, [R[3], R[4], R[5], R[6], R[7], R[8]], Y - 1.4, Y + 5.6, cap="#4a4d50")
    roof("ch_slate", BR, quad(F, [R[1], R[2], R[3], R[8]]), Y + E, 2.2, "hip", 0.0)
    W = F.W
    w1 = Op(1.45, 1.35, 1.2, 1.45, "round")
    d = Op(4.05, 1.75, 0.22, 2.35, "round")
    w2 = Op(6.6, 1.25, 1.2, 1.5, "round")
    F.wall(P, 0, W, -0.6, 4.25, [w1, d, w2], t=0.3)
    for o in (w1, w2):
        F.sash(o, WHITE, 3, 4, None, t=0.3, lit=True)
        F.arch_band(P, o, 0.16, 0.07, foot=False)
        F.box("#3c4248", o.x0 - 0.18, o.x1 + 0.18, 1.06, 1.2, 0.16)
        F.box("#5a5f64", o.x0, o.x1, 0.12, 0.62, 0.03)        # cellar grille
    F.arch_band("#e4e5ea", d, 0.3, 0.1)
    F.arch_band("#cfd1d8", d, 0.1, 0.15)
    F.door(d, "#4a2416", 0.3, leaves=2, handle="#8a8378")
    if not K.FAR:                                            # gilded spokes and scrolls in the fanlight
        for i in range(1, 8):
            a = math.pi * i / 8
            r = d.w / 2 - 0.04
            F.beam(IRON, (d.cx + 0.3 * math.cos(a), 0.27, d.z1 + 0.05 + 0.3 * math.sin(a)), (d.cx + r * math.cos(a), 0.27, d.z1 + 0.05 + r * math.sin(a) * 0.95), 0.025)
        for r in (0.3, 0.62, 0.8):
            p = [(d.cx + r * math.cos(math.pi * i / 14), 0.255, d.z1 + 0.05 + r * math.sin(math.pi * i / 14)) for i in range(15)]
            for a, b in zip(p, p[1:]):
                F.beam(GOLD, a, b, 0.045 if r < 0.8 else 0.06)
        for i in range(7):
            a = math.pi * (i + 0.5) / 7
            F.disc(GOLD, d.cx + 0.7 * math.cos(a), d.z1 + 0.05 + 0.7 * math.sin(a), 0.07, 0.07, -0.24, 6, 0.02)
    F.box("#4c4e50", d.x0 - 0.35, d.x1 + 0.35, -0.4, 0.2, 0.3)
    F.box("#4c4e50", 0, W, -0.6, 0.12, 0.05)
    F.cornice(P, 0, W, 4.0, [(0.08, 0.12), (0.16, 0.13)])
    F.box("#f0eee6", w1.x1 + 0.12, w1.x1 + 0.52, 1.5, 2.7, 0.05)      # a plain notice board
    F.text("GALLERY", (w1.x1 + 0.32), 2.5, 0.06, 0.09, "#3a3a3a", 0.36)
    xs = (1.45, 4.05, 6.6)
    sashes(F, BR, 0, W, 4.25, E, [(4.55, 2.35, xs, 1.05, 1, 3), (7.75, 1.5, xs, 1.05, 1, 3)], head="rc_brick_red")
    for x in xs:
        F.railing(x - 0.72, x + 0.72, 4.5, 0.85, 0.38, gap=0.13)
        for i in range(5):
            F.disc(GOLD, x - 0.5 + i * 0.25, 5.2, 0.035, 0.035, 0.4, 6, 0.02)
    F.cornice(WHITE, 0, W, E - 0.35, [(0.12, 0.12), (0.24, 0.1), (0.4, 0.13)])
    F.box(BR, 0, W, E, E + 0.6, 0.0, 0.28, "FKLRT", always=True)
    F.box(STONE, 0, W, E + 0.6, E + 0.72, 0.06, 0.32, "FKLRT")
    F.pipe(0.15, 0.2, E - 0.5)
    F.chimney(BR, 0.7, 3.5, E, E + 4.0, 0.8, 1.6, 4)
    F.chimney(BR, W - 0.6, 3.5, E, E + 3.8, 0.7, 1.3, 3)


# ------------------------------------------------------------------------------ weatherboard shops

def cider_house():   # B18: cream weatherboard jettied over a deep blue shop
    Y = 7.5
    R = [(-1854.3, -19.2), (-1864.8, -12.2), (-1865.9, -11.6), (-1868.1, -15.6), (-1856.5, -23.1), (-1856.1, -23.4), (-1854.0, -19.4)]
    F = Frame(R[5], R[6], R[2], Y)
    W = F.W
    CB, RE = "rc_board_cream", "rc_cream"
    BL = "#22365e"
    J, z1, E = 0.55, 3.15, 8.4
    body("rc_brick_br", R, Y - 1.2, Y + z1, skip=[(R[5], R[6])], edges={(R[4], R[3]): RE, (R[4], R[5]): RE})
    fl, fr, bl, br = back(F, 0, -J), back(F, W, -J), (-1865.9, -11.6), (-1868.1, -15.6)
    up = quad(F, [fl, fr, bl, br])
    west = (up[1], up[2]) if up[1][1] < up[0][1] else (up[0], up[3])
    body(CB, up, Y + z1, Y + E, skip=[(up[0], up[1]), west])
    roof("rc_tile", CB, up, Y + E, 2.4, "x")
    F.f("#e4dcc4", [(0, -J, z1), (0, 0, z1), (W, 0, z1), (W, -J, z1)][::-1])
    F.shopfront(0, W, z1, BL, BL, [("w", 1.5), ("d", 0.95), ("w", 0.9)], "", trim="#2c4576", fh=0.25, back="#4a3a2c", goods=["#8a5a2c", "#c08a3c", "#5a3a22", "#3a5a3a", "#d8b060"])
    U = Frame(up[0], up[1], up[2], Y)
    lo = [Op(W * 0.3, 0.95, 4.25, 1.65), Op(W * 0.72, 0.8, 4.25, 1.65)]
    hi = [Op(W * 0.3, 0.95, 6.65, 1.3), Op(W * 0.72, 0.8, 6.65, 1.3)]
    U.wall(CB, 0, W, z1, E, lo + hi, t=0.08)
    for o in lo + hi:
        U.sash(o, "#efe8d6", 1, 3, "#efe8d6", t=0.08)
        U.box("#efe8d6", o.x0 - 0.12, o.x1 + 0.12, o.z1, o.z1 + 0.14, 0.07)
    U.box("#31486e", 0.1, W - 0.1, z1 + 0.02, z1 + 0.62, 0.08)
    U.text("CIDER HOUSE", W / 2, z1 + 0.33, 0.1, 0.27, "#e9e2cc", W * 0.7)
    U.box("#efe8d6", -0.03, W + 0.03, z1 + 0.62, z1 + 0.72, 0.14)
    U.cornice("#efe8d6", 0, W, E - 0.2, [(0.16, 0.2)])
    for x in (0.0, W):
        U.box("#efe8d6", x - 0.07, x + 0.07, z1, E, 0.04, 0.07)
    V = Frame(*west, up[3] if west[0] == up[1] else up[1], Y)   # the west side over the alley
    x = V.loc((west[0][0], west[0][1]))[0]
    near = 1.3 if x < 1 else V.W - 1.3
    o = Op(near, 1.2, 4.3, 1.65)
    V.wall(RE, 0, V.W, z1, E, [o])
    V.sash(o, "#efe8d6", 3, 3, "#efe8d6")
    F.chimney("rc_brick_br", W / 2, 6.0, E + 0.8, E + 4.0, 1.4, 0.8, 4)


def gift_shop():     # B19: white weatherboard over an orange shop, a steep tiled roof
    Y = 7.42
    R = [(-1851.9, -14.8), (-1862.8, -8.2), (-1864.8, -12.2), (-1854.3, -19.2), (-1854.0, -19.4), (-1853.6, -19.7), (-1851.1, -15.3)]
    F = Frame(R[5], R[6], R[1], Y)
    W = F.W
    WB = "rc_board_white"
    J, z1, E = 0.4, 2.95, 6.9
    body("rc_brick_br", R, Y - 1.2, Y + z1, skip=[(R[5], R[6])])
    up = quad(F, [back(F, 0, -J), back(F, W, -J), R[1], R[2]])
    body(WB, up, Y + z1, Y + E, skip=[(up[0], up[1])])
    roof("rc_tile", "rc_tile", up, Y + E, 4.2, "x", 0.3)
    F.f("#d8d6ce", [(0, -J, z1), (0, 0, z1), (W, 0, z1), (W, -J, z1)][::-1])
    F.shopfront(0, W, z1, "#c9702e", "#c9702e", [("w", 1.6), ("d", 0.95), ("w", 1.2)], "", trim="#8d8a80", fh=0.2, back="#e0c8a0")
    U = Frame(up[0], up[1], up[2], Y)
    lo = [Op(W * 0.27, 1.0, 4.2, 1.6), Op(W * 0.72, 1.0, 4.2, 1.6)]
    U.wall(WB, 0, W, z1, E, lo, t=0.08)
    for o in lo:
        U.sash(o, WHITE, 1, 2, WHITE, t=0.08)
    U.box("#8f8c84", 0.05, W - 0.05, z1 + 0.02, z1 + 0.6, 0.07)
    U.text("GIFTS & CARDS", W / 2, z1 + 0.32, 0.09, 0.25, "#efece2", W * 0.75)
    U.cornice(WHITE, 0, W, E - 0.18, [(0.14, 0.18)])
    for x in (0.0, W):
        U.box(WHITE, x - 0.06, x + 0.06, z1, E, 0.03, 0.06)
    U.dormer(W / 2, 1.0, E + 0.75, 1.3, 1.15, WHITE, "rc_tile")


def bootmaker():     # B20: narrow brown brick house, its blank side to the open space
    Y = 7.4
    R = [(-1851.9, -14.8), (-1850.0, -11.3), (-1849.8, -11.0), (-1860.0, -3.5), (-1862.8, -8.2)]
    F = Frame(R[0], R[2], R[4], Y)
    BR, E, W = "rc_brick_br", 9.9, F.W
    body(BR, R, Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2])])
    roof("rc_tile", BR, quad(F, [R[0], R[2], R[3], R[4]]), Y + E, 2.4, "x")
    F.shopfront(0, W, 3.35, "#1f3a30", "#1f3a30", [("w", 1.5), ("d", 0.95)], "BOOT REPAIRS", "#e2cf9a", size=0.24, back="#6a4a34")
    xs = (W * 0.28, W * 0.74)
    sashes(F, BR, 0, W, 3.35, E, [(4.15, 1.75, xs, 0.95, 1, 3), (7.05, 1.5, xs, 0.95, 1, 3)], head="rc_brick_rb")
    F.cornice(STONE, 0, W, E - 0.25, [(0.12, 0.12), (0.26, 0.13)])
    F.chimney(BR, W - 0.45, 5.2, E, E + 4.0, 0.7, 1.7, 4)
    F.lantern(W * 0.5, 4.75, 0.75)
    # the blank side to the open space: a chimney breast, a string course and two old windows bricked up
    S = Frame(R[2], R[3], R[0], Y)
    m = S.W * 0.5
    S.box(BR, m - 0.95, m + 0.95, -1.2, 7.2, 0.32)
    S.f(BR, [(m - 0.95, -0.32, 7.2), (m + 0.95, -0.32, 7.2), (m + 0.6, 0, 8.0), (m - 0.6, 0, 8.0)])
    blocked(S, "rc_brick_or", [(S.W * 0.2, 4.3, 0.95, 1.6), (S.W * 0.8, 1.3, 0.95, 1.7)])
    S.box("rc_brick_rb", 0, m - 0.95, 3.5, 3.66, 0.05)
    S.box("rc_brick_rb", m + 0.95, S.W, 3.5, 3.66, 0.05)


# ------------------------------------------------------------------------------ the low cream restaurant

def bistro():        # B23 and B22: one storey behind a tall parapet; cream front, brick and render bands over
    Y = 7.3
    R1 = [(-1841.6, -17.1), (-1839.7, -13.4), (-1820.2, -25.2), (-1822.3, -29.3), (-1827.0, -26.3), (-1840.1, -18.1)]
    R2 = [(-1839.7, -13.4), (-1839.2, -12.4), (-1836.9, -8.7), (-1817.4, -20.6), (-1815.0, -22.2), (-1817.2, -25.5), (-1817.9, -26.6), (-1820.2, -25.2)]
    F = Frame(R1[0], R2[2], R1[2], Y)
    W, BR = F.W, "rc_brick_br"
    H = 4.3
    body(BR, R1, Y - 1.4, Y + H, skip=[(R1[0], R1[1]), (R1[1], R1[2])], cap="#55585a")
    body(BR, R2, Y - 1.4, Y + H, skip=[(R2[0], R2[1]), (R2[1], R2[2]), (R2[0], R2[7])], cap="#55585a")
    CR, TR = "#e3d9ae", "#efe7c6"
    e = 7.45
    F.shopfront(0, e, 3.35, CR, TR, [("w", 1.3), ("w", 1.7), ("d", 1.05), ("w", 1.2)], "GRILL ROOM", "#8c3a2a", fh=0.62, size=0.3, riser=0.75, trim=TR, back="#3a3630",
                goods=["#7a3428", "#c8a060", "#5a7a4a", "#d8d0c0"], mull=1)
    F.f("#a5a8a8", [(-0.05, -0.62, 3.35), (e + 0.05, -0.62, 3.35), (e + 0.05, 0, 3.62), (-0.05, 0, 3.62)])     # lead canopy
    F.box("#8a8d8e", -0.05, e + 0.05, 3.27, 3.35, 0.62, 0.0, "FLRB")
    d = Op(8.55, 1.0, 0.02, 2.35)
    F.wall(BR, e, W, -0.6, 3.62, [d])
    F.door(d, CR, 0.16, glazed=0.55)
    for s in (-1, 1):
        F.box(TR, d.cx + s * 0.62 - 0.1, d.cx + s * 0.62 + 0.1, -0.2, 2.45, 0.1)
    F.cornice(TR, d.cx - 0.75, d.cx + 0.75, 2.42, [(0.1, 0.22), (0.24, 0.12)])
    F.wall(BR, 0, W, 3.62, 4.2)
    F.wall("rc_render", 0, W, 4.2, 5.2)
    F.box("#d8d3c4", 0, W, 4.14, 4.24, 0.06)
    F.cornice("#cfc8b4", 0, W, 5.2, [(0.16, 0.1), (0.28, 0.13)])
    F.dentils("#cfc8b4", 0, W, 5.1, 0.13, 0.11, 0.12, 0.3)
    F.wall(BR, 0, W, 5.4, 6.35)
    F.box("#c9c4b6", 0, W, 6.35, 6.45, 0.05, 0.4, "FKLRTB", always=True)
    for x, m in ((0.0, "L"), (W, "R")):
        F.f(BR, [(x, 0.35, H - 0.2), (x, 0, H - 0.2), (x, 0, 6.35), (x, 0.35, 6.35)] if m == "L" else [(x, 0, H - 0.2), (x, 0.35, H - 0.2), (x, 0.35, 6.35), (x, 0, 6.35)])
    F.f(BR, [(W, 0.35, H - 0.2), (0, 0.35, H - 0.2), (0, 0.35, 6.35), (W, 0.35, 6.35)])
    for x in (0.6, e - 0.2, W - 0.35):                         # small wall lamps
        F.lantern(x, 2.55 if x > e else 3.0, 0.45, 0.75) if x > e - 0.3 else None


# ------------------------------------------------------------------------------ the two pubs

def jolly_knight():  # B179: narrow brown brick front; brick and old render on the side by the open space
    Y = 7.1
    R = [(-1837.5, 6.5), (-1840.9, 0.9), (-1851.7, 7.3), (-1849.9, 10.3), (-1855.7, 13.7), (-1857.2, 11.3), (-1869.3, 18.4), (-1865.7, 24.4),
         (-1864.9, 24.0), (-1860.5, 21.4), (-1855.6, 18.5), (-1853.6, 17.3), (-1847.8, 13.9), (-1848.3, 12.9)]
    F = Frame(R[0], R[1], R[2], Y)
    BR, GR, W, E = "rc_brick_br", "rc_grey", F.W, 10.0
    fr = [R[0], R[1], R[2], R[3], R[13]]
    body(BR, fr, Y - 1.2, Y + E, skip=[(R[0], R[1]), (R[1], R[2])], edges={(R[2], R[3]): GR})
    body(BR, [R[13], R[3], R[4], R[5], R[6], R[7], R[8], R[9], R[10], R[11], R[12]], Y - 1.4, Y + 5.4, cap="#4a4d50", edges={(R[5], R[6]): GR, (R[3], R[4]): GR})
    roof("ch_slate", BR, quad(F, [R[0], R[1], R[2], R[13]]), Y + E, 1.9, "x", 0.15)
    BK = "#191a1c"
    F.shopfront(0, W, 3.7, BK, "#111214", [("w", 1.5), ("d", 1.0), ("w", 1.5)], "THE JOLLY KNIGHT", "#cfa94c", fh=0.6, size=0.32, riser=0.9, trim="#26282b", back="#4a2c1c", mull=2,
                goods=["#8a5a2c", "#b8803c", "#5a3a22"])
    xs = (1.45, W - 1.6)
    sashes(F, BR, 0, W, 3.7, E, [(4.55, 1.75, xs, 1.0, 1, 3), (7.35, 1.55, xs, 1.0, 1, 3)], col="#2a2c2e", head="rc_brick_rb")
    F.quoins("rc_brick_rb", W, 3.7, E - 0.3, -1, 0.03)
    F.box("#8c8576", 0, W, E - 0.22, E, 0.1)
    F.hanging(W - 0.4, 6.7, 0.45, 0.95, 1.35, "#231a16", "JOLLY KNIGHT", size=0.15,
              art=[("#6a4030", 0.36, 0.42, 0.12, 4), ("#c0b8a8", 0.17, 0.26, 0.16, 8), ("#8a2f26", 0.1, 0.12, 0.42, 5), ("#231a16", 0.12, 0.035, 0.2, 4)])
    for x in (W * 0.5, W - 0.9):
        F.box(IRON, x - 0.1, x + 0.1, 4.0, 4.2, 0.35)
    # the side on the open space: the front's brown brick returns round the corner, then old lime render to first-floor
    # height with brick above, a brick chimney breast stepping in to its stack, a few odd windows and a downpipe
    S = Frame(R[1], R[2], R[0], Y)
    D = S.W
    X = lambda d: D - d if front_right else d                  # d = metres back from the street
    front_right = S.loc(R[1])[0] > D / 2
    span = lambda a, b: (min(X(a), X(b)), max(X(a), X(b)))
    ret, ca, cb, zr = 1.7, 5.4, 7.9, 4.2
    low = [Op(X(3.5), 0.9, 1.35, 1.5)]
    mid = [Op(X(3.5), 1.0, 5.0, 1.65), Op(X(10.0), 1.0, 5.0, 1.65)]
    high = [Op(X(3.5), 0.95, 7.7, 1.3)]
    far_low = [Op(X(10.2), 0.8, 1.5, 1.3)]
    S.wall(BR, *span(0, ret), -1.2, zr, [])
    S.wall(GR, *span(ret, D), -1.2, zr, low + far_low)
    S.wall(BR, 0, D, zr, E, mid + high)
    for o in low + far_low + mid + high:
        S.sash(o, "#e4e0d4", 1, 3 if o.h > 1.4 else 1, head=None if o in low + far_low else "rc_brick_rb")
    S.box("#7d776c", *span(ret, D), -0.9, 0.45, 0.06, always=True)
    S.box("#8a8171", *span(ret, D), zr - 0.06, zr + 0.08, 0.07)
    for i in range(int(zr / 0.6)):                             # brick toothing where the render was cut back
        S.box(BR, *span(ret, ret + (0.42 if i % 2 else 0.2)), 0.1 + i * 0.6, 0.4 + i * 0.6, 0.012, 0.0, "F")
    S.box(BR, *span(ca, cb), -0.9, 6.3, 0.42, always=True)      # the breast, its shoulders and the flue above
    S.box("#7b7365", *span(ca - 0.05, cb + 0.05), 6.3, 6.42, 0.47, always=True)
    S.box(BR, *span(ca + 0.45, cb - 0.45), 6.42, E + 1.2, 0.3, 0.3, "FLRTK", always=True)
    for z in (E - 0.35, E - 0.17):
        S.box(BR, *span(0, D), z, z + 0.1, 0.05 if z < E - 0.2 else 0.1)
    for z in (3.0, 7.0):                                       # tie-bar plates
        S.disc("#2a2c2e", X(8.9), z, 0.17, 0.17, 0.05, 10)
    S.pipe(X(1.95), 0.1, E - 0.4)
    S.pipe(X(11.4), 0.1, E - 0.4)
    S.beam("#26282a", (X(9.4), -0.1, 4.75), (X(11.4), -0.1, 4.55), 0.08)
    S.chimney(BR, X((ca + cb) / 2), 0.35, E + 1.0, E + 3.9, 1.6, 0.8, 4)


def kings_head():    # B172: cream upper floors with raised letters, black and gold fascia, brown-red glazed tiles
    Y = 6.9
    R = [(-1848.3, 12.9), (-1837.5, 6.5), (-1831.0, 19.6), (-1848.6, 26.9), (-1851.7, 20.6), (-1853.6, 17.3), (-1847.8, 13.9)]
    CR, TL, BK = "rc_cream", "rc_glaze", "#17181a"
    F, S = Frame(R[1], R[2], R[4], Y), Frame(R[2], R[3], R[1], Y + 0.1)
    E = 9.5
    body(CR, R, Y - 1.2, Y + E, skip=[(R[1], R[2]), (R[2], R[3])])
    roof("ch_slate", CR, quad(F, [R[1], R[2], R[3], R[6]]), Y + E, 2.6, "hip", 0.2)
    W = F.W

    def ground(G, x0, x1, wins, doors, words):
        ops = [Op(c, w, 0.95, 1.95) for c, w in wins] + [Op(c, w, 0.02, 2.9) for c, w in doors]
        G.wall(TL, x0, x1, -0.6, 3.1, ops, t=0.22, reveal="#3a1a14")
        for o in ops[:len(wins)]:
            G.frame(o, "#1f2022", 0.22, 0.09, 0.06)
            G.pane(("rc_glass", "#ffb060"), o, 0.22)
            n = max(1, int(o.w / 0.55))
            G.bars(o, "#26282a", 0.22, n - 1, 0, 0.05)
            G.rect("#26282a", o.x0, o.x1, o.z0 + 1.42, o.z0 + 1.48, 0.18)
            if not K.FAR:                                       # rounded heads in the lower lights
                for i in range(n):
                    w = o.w / n
                    a = Op(o.x0 + w * (i + 0.5), w - 0.08, o.z0 + 0.1, 0.95, "round")
                    G.arch_band("#4a4c4e", a, 0.04, 0.02, y=0.205, foot=False)
            G.box("#b9b2a2", o.x0 - 0.08, o.x1 + 0.08, 0.84, 0.95, 0.08)
        for o in ops[len(wins):]:
            G.door(o, "#1d1512", 0.22, glazed=0.45, leaves=2 if o.w > 1.3 else 1, light=0.6)
            for s in (-1, 1):
                x = o.cx + s * (o.w / 2 + 0.17)
                G.box(BK, x - 0.14, x + 0.14, -0.3, 3.1, 0.13)
                G.box(BK, x - 0.2, x + 0.2, 3.0, 3.95, 0.36)     # carved consoles through the fascia
        G.box("#2a2c2e", x0, x1, -0.6, 0.18, 0.06)
        G.box(BK, x0, x1, 3.1, 3.72, 0.16, always=True)
        G.cornice(BK, x0, x1, 3.72, [(0.28, 0.1), (0.42, 0.14)], ret=False)
        for z in (3.17, 3.63):
            G.box(GOLD, x0, x1, z, z + 0.025, 0.17, 0.0, "F")
        for t, x, w in words:
            if w < 1.5:                                         # between the door's consoles: a board as proud as they are
                G.box(BK, x - 0.71, x + 0.71, 3.2, 3.62, 0.34)
            G.text(t, x, 3.41, 0.355 if w < 1.5 else 0.18, 0.36, "#e0b654", w)

    # left is the Boley Hill corner; the door stands left of the middle
    ground(F, 0, W, [(1.6, 1.5), (4.0, 1.2), (8.6, 1.7), (11.6, 1.5)], [(6.2, 1.5)],
           [("FAMILY HOTEL", 2.7, 3.4), ("KING'S HEAD", 6.2, 1.35), ("COMMERCIAL HOTEL", 10.8, 5.6)])
    if not K.FAR:                                               # ironwork cresting over the door
        for i in range(9):
            x = 5.4 + i * 0.2
            h = 0.75 - abs(i - 4) * 0.13
            F.beam(IRON, (x, -0.3, 3.96), (x, -0.3, 3.96 + h), 0.03)
            F.disc(IRON, x, 3.96 + h * 0.6, 0.09, 0.09, 0.31, 6, 0.02)
        F.beam(IRON, (5.3, -0.3, 4.2), (7.1, -0.3, 4.2), 0.03)
    xs = (1.6, 4.3, 7.4, 10.2, 12.9)
    seg = [Op(x, 1.05, 4.75, 1.75, "seg" if i % 2 else "", 0.22) for i, x in enumerate(xs)]
    top = [Op(x, 1.05, 7.65, 1.25) for x in xs]
    F.wall(CR, 0, W, 3.96, E, seg + top)
    for o in seg + top:
        F.sash(o, "#22252a", 2, 3, "#ddd2b2")
    F.box("#e9dfc2", 0, W, 4.2, 4.32, 0.05)
    F.text("KING'S HEAD HOTEL", W / 2, 7.12, 0.05, 0.62, "#a78f52", W * 0.8)
    F.cornice("#e9dfc2", 0, W, E - 0.3, [(0.14, 0.14), (0.34, 0.16)])
    F.hanging(3.0, 5.6, 0.55, 1.15, 0.8, "#14181a", "KING'S HEAD", "#d9b45c", 0.22)
    F.lantern(W - 0.5, 4.75, 0.8)
    SW = S.W
    ground(S, 0, SW, [(SW - 1.7, 1.5), (SW - 4.3, 1.5), (SW - 9.6, 1.5), (SW - 13.0, 1.4), (SW - 16.2, 1.4)], [(SW - 6.8, 1.2)], [("KING'S HEAD HOTEL", SW - 2.9, 5.0)])      # clear of the door's console at SW - 5.8
    xs = [SW - 1.7 - i * 3.1 for i in range(6)]
    a = [Op(x, 1.05, 4.75, 1.75) for x in xs] + [Op(x, 1.05, 7.65, 1.25) for x in xs]
    S.wall(CR, 0, SW, 3.96, E - 0.1, a)
    for o in a:
        S.sash(o, "#22252a", 2, 3, "#ddd2b2")
    S.cornice("#e9dfc2", 0, SW, E - 0.4, [(0.14, 0.14), (0.34, 0.16)])
    F.chimney("rc_brick_br", 0.9, 8.0, E, E + 4.3, 0.9, 1.8, 4)
    F.chimney("rc_brick_br", W - 0.9, 5.0, E, E + 4.3, 0.9, 1.8, 4)


# ------------------------------------------------------------------------------ the row past the Corn Exchange

def cafe_bar():      # B191: black front with one wide curved-headed window; grey-brown brick
    Y = 7.0
    R = [(-1829.6, 1.5), (-1831.1, 2.5), (-1828.5, 7.1), (-1821.8, 3.2), (-1820.1, 2.2), (-1818.8, 2.3), (-1808.7, -3.1), (-1811.0, -6.4),
         (-1816.2, -3.7), (-1817.4, -5.7)]
    F = Frame(R[1], R[2], R[4], Y)
    BR, BK, W, E = "rc_brick_grey", "#141517", F.W, 8.9
    body(BR, R, Y - 1.4, Y + E, skip=[(R[1], R[2])])
    roof("ch_slate", BR, quad(F, [R[1], R[2], R[7], R[6]]), Y + E, 1.4, "hip", 0.0)
    big = Op(2.35, 3.7, 0.85, 1.35, "seg", 0.55)
    F.wall(BK, 0, W, -0.6, 3.6, [big], t=0.18)
    F.display(big, 0.18, "#4a342a", ["#8a6a4a", "#c8b088", "#6a4a34", "#e0d8c8"], 0.9)
    F.frame(big, WHITE, 0.18, 0.1, 0.1)
    F.arch_band(WHITE, big, 0.13, 0.06, foot=False)
    F.bars(big, WHITE, 0.18, 2, 0, 0.09, 0.09)
    F.rect("#a9b3b6", big.x0, big.x1, 0.9, 1.32, 0.15)          # frosted lower lights
    F.box(WHITE, big.x0 - 0.1, big.x1 + 0.1, 0.72, 0.85, 0.12)
    F.box("#26282b", 4.6, W - 0.1, 0.3, 2.6, 0.05)               # a plain panel by the party wall
    F.text("TAPAS", 4.88, 2.3, 0.06, 0.11, "#d8d4c8", 0.45)
    F.cornice("#2a2c2f", 0, W, 3.35, [(0.12, 0.1), (0.26, 0.15)])
    F.text("CELLAR BAR", 2.35, 3.13, 0.02, 0.23, "#e6e2d6", 3.0)
    xs = (1.35, 3.95)
    sashes(F, BR, 0, W, 3.6, E, [(4.2, 1.8, xs, 1.15, 1, 3), (6.85, 1.45, xs, 1.15, 1, 3)], sill="#24262a", head="rc_brick_rb")
    F.cornice(WHITE, 0, W, E - 0.25, [(0.12, 0.12), (0.28, 0.13)], ret=False)
    F.pipe(W - 0.1, 0.1, E - 0.4, "#b9a68a")
    Ret = Frame(R[0], R[1], R[4], Y)
    Ret.box(BK, 0, Ret.W, -0.6, 3.6, 0.01)
    F.chimney(BR, W - 0.5, 4.0, E, E + 3.4, 0.7, 1.5, 4)


def wine_shop():     # B192: cream front with an arch at each end, green doors and a small-paned window; orange brick
    Y = 6.9
    R = [(-1824.8, 13.6), (-1828.5, 7.1), (-1821.8, 3.2), (-1818.1, 9.6)]
    F = Frame(R[0], R[1], R[2], Y)
    BR, CR, GN, W, E = "rc_brick_or", "#ebe5c8", "#1f5a34", F.W, 10.0
    body(BR, R, Y - 1.4, Y + E, skip=[(R[0], R[1])])
    roof("ch_slate", BR, quad(F, R), Y + E, 1.8, "x", 0.1)
    d1, d2 = Op(1.0, 1.0, 0.05, 2.45, "round"), Op(W - 1.0, 1.0, 0.05, 2.45, "round")
    mid = Op(W / 2, 3.0, 0.85, 1.75)
    F.wall(CR, 0, W, -0.6, 3.75, [d1, d2, mid], t=0.3)
    for o in (d1, d2):
        F.door(Op(o.cx, o.w, o.z0, 2.2), GN, 0.3, panel="#2a6e42")
        F.pane(CR, Op(o.cx, o.w, 2.75, o.z1 - 2.75, "round"), 0.3) if not K.FAR else None
        F.rect(("rc_glass", "#ffb060"), o.x0, o.x1, 2.25, 2.75, 0.29) if not K.FAR else None
        F.arch_band("#f4efd8", o, 0.18, 0.1)
        F.arch_band(CR, o, 0.34, 0.05)
        F.disc("#a5884c", o.cx, 3.05, 0.17, 0.22, -0.22, 10, 0.08)   # a gilt mask in the arch
    F.display(mid, 0.3, "#3a4a34", ["#5a1f24", "#2f4a2c", "#7a5a2c", "#8a2f34", "#3c5a3a"], 0.8)
    F.frame(mid, GN, 0.3, 0.09, 0.09)
    F.bars(mid, GN, 0.3, 5, 3, 0.05, 0.07)
    F.box(GN, 0, W, -0.6, 0.4, 0.05)
    F.box(GN, mid.x0 - 0.15, mid.x1 + 0.15, 0.7, 0.85, 0.14)
    F.box("#70777a", mid.x0 - 0.2, mid.x1 + 0.2, 2.78, 3.5, 0.14)
    F.box("#4d5356", mid.x0 - 0.3, mid.x1 + 0.3, 3.5, 3.66, 0.26)
    F.text("WINE MERCHANT", mid.cx, 3.14, 0.155, 0.33, "#dccf9c", 3.0)
    F.box("#f4efd8", 0, W, 3.68, 3.8, 0.14)
    xs = (1.2, W / 2, W - 1.2)
    sashes(F, BR, 0, W, 3.75, E, [(4.4, 1.85, xs, 1.05, 1, 3), (7.25, 1.6, xs, 1.05, 1, 3)], sill="#3a3c40", head="rc_brick_red")
    F.cornice(WHITE, 0, W, E - 0.25, [(0.12, 0.12), (0.26, 0.13)], ret=False)
    F.hanging(W * 0.33, 6.6, 0.75, 0.75, 0.8, "#4a1f28", "WINES", "#d8c48a", 0.17)
    F.chimney(BR, W - 0.5, 3.4, E, E + 3.6, 0.8, 1.6, 4)


def fishmonger():    # B183: a narrow orange-brown front and a long flank to Northgate
    Y = 6.75
    R = [(-1823.1, 16.4), (-1824.8, 13.6), (-1818.1, 9.6), (-1804.9, 1.9), (-1803.1, 5.4), (-1801.9, 4.9), (-1801.4, 6.0), (-1820.9, 17.1)]
    F, S = Frame(R[0], R[1], R[2], Y), Frame(R[7], R[6], R[2], Y - 0.35)
    T = Frame(R[0], R[7], R[2], Y - 0.1)
    BR, NV, E, W = "rc_brick_or", "#1a2433", 10.6, F.W
    body(BR, [R[0], R[1], R[2], (-1814.6, 13.5), R[7]], Y - 1.4, Y + E, skip=[(R[0], R[1]), (R[0], R[7]), (R[7], (-1814.6, 13.5))])
    body("rc_brick_br", [R[2], R[3], R[4], R[5], R[6], (-1814.6, 13.5)], Y - 2.2, Y + 6.0, skip=[(R[6], (-1814.6, 13.5))], cap="#4a4d50")
    roof("ch_slate", BR, quad(F, [R[7], R[1], R[2], (-1814.6, 13.5)]), Y + E, 1.6, "hip", 0.0)
    F.shopfront(0, W, 3.6, NV, NV, [("w", 1.6), ("d", 0.9)], "FISHMONGER", "#d8c890", size=0.26, back="#d8dce0", goods=["#e8ecee", "#9ab4c0", "#d88a6a", "#c8d4d8"], trim="#26344a")
    sashes(F, BR, 0, W, 3.6, E, [(4.4, 1.8, (W / 2,), 1.5, 2, 3), (7.4, 1.6, (W / 2,), 1.5, 2, 3)], head="rc_brick_red")
    T.shopfront(0, T.W, 3.7, NV, NV, [("w", 1.0)], "", trim="#26344a", back="#d8dce0", lights=1)
    T.wall(BR, 0, T.W, 3.7, E + 0.1)
    n = 7.3
    far_right = S.loc(R[7])[0] > 1
    x0, x1 = (S.W - n, S.W) if far_right else (0, n)
    S.shopfront(x0, x1, 3.95, NV, NV, [("w", 1.6), ("d", 1.0), ("w", 1.6)], "FRESH FISH DAILY", "#d8c890", size=0.26, back="#d8dce0", goods=["#e8ecee", "#9ab4c0", "#d88a6a"], trim="#26344a")
    sashes(S, BR, x0, x1, 3.95, E + 0.35, [(4.8, 1.8, (x0 + 1.4, x0 + 3.6, x0 + 5.9), 1.0, 1, 3), (7.7, 1.6, (x0 + 1.4, x0 + 3.6, x0 + 5.9), 1.0, 1, 3)])
    a, b = (0, x0) if far_right else (x1, S.W)
    xs = [a + (b - a) * (i + 0.5) / 5 for i in range(5)]
    sashes(S, "rc_brick_br", a, b, -1.2, 6.35, [(1.2, 1.6, xs, 1.0, 1, 3), (3.9, 1.5, xs, 1.0, 1, 3)])
    for G, zz in ((F, E), (T, E + 0.1), (S, E + 0.35)):
        g0, g1 = (x0, x1) if G is S else (0, G.W)
        G.cornice(STONE, g0, g1, zz - 0.3, [(0.12, 0.12), (0.28, 0.18)], ret=False)
    F.lantern(W * 0.12, 4.7, 0.75)
    F.chimney(BR, 0.6, 3.2, E, E + 3.6, 0.7, 1.4, 3)


def coffee_house():  # B184: red brick flank with pale stone quoins, a painted stone front
    Y = 6.7
    R = [(-1814.8, 37.9), (-1818.2, 31.0), (-1799.0, 20.0), (-1795.3, 26.6)]
    F, S = Frame(R[0], R[1], R[2], Y), Frame(R[1], R[2], R[0], Y - 0.2)
    BR, PS, W, E = "rc_brick_red", "rc_cream", F.W, 10.4
    body(BR, R, Y - 1.6, Y + E, skip=[(R[0], R[1]), (R[1], R[2])])
    roof("ch_slate", BR, quad(F, R), Y + E, 2.4, "hip", 0.0)
    F.shopfront(0, W, 3.7, "#2a2320", "#1d1917", [("w", 2.2), ("d", 1.1), ("w", 2.2)], "COFFEE HOUSE", "#e4d2a0", size=0.34, back="#8a6240", goods=["#4a2e1e", "#d8c4a0", "#8a5a34", "#e8e0d0"])
    xs = (1.3, W / 2, W - 1.3)
    o = sashes(F, PS, 0, W, 3.7, E, [(4.5, 2.0, xs, 1.1, 1, 3), (7.6, 1.6, xs, 1.1, 1, 3)])
    for v in o:
        F.box("#d9cfb4", v.x0 - 0.2, v.x1 + 0.2, v.z1 + 0.02, v.z1 + 0.24, 0.12)
        F.box("#d9cfb4", v.cx - 0.12, v.cx + 0.12, v.z1, v.z1 + 0.34, 0.16)
    F.quoins("#cfc5aa", 0, 3.8, E - 0.5, 1)
    F.quoins("#cfc5aa", W, 3.8, E - 0.5, -1)
    F.cornice("#d9cfb4", 0, W, E - 0.4, [(0.14, 0.14), (0.26, 0.12), (0.46, 0.14)])
    F.box(PS, 0, W, E, E + 0.7, 0.0, 0.3, "FKLRT", always=True)
    SW = S.W
    right = S.loc(R[1])[0] > 1                                  # the High Street corner
    x0, x1 = (SW - 3.4, SW) if right else (0, 3.4)
    S.shopfront(x0, x1, 3.9, "#2a2320", "#1d1917", [("w", 2.0)], "COFFEE", "#e4d2a0", size=0.3, back="#8a6240")
    c = (x0 + x1) / 2
    S.wall(BR, x0, x1, 3.9, E + 0.2, [])
    a, b = (0, x0) if right else (x1, SW)
    xs = [a + (b - a) * (i + 0.5) / 5 for i in range(5)]
    sashes(S, BR, a, b, -1.4, E + 0.2, [(1.3, 1.9, xs, 1.1, 1, 3), (4.7, 1.9, xs, 1.1, 1, 3), (7.8, 1.6, xs, 1.1, 1, 3)], head="#cfc5aa")
    S.quoins("#d8cfb4", SW if right else 0, 3.95, E - 0.3, -1 if right else 1, 0.05, 0.75, 0.48)
    S.quoins("#d8cfb4", 0 if right else SW, -0.4, E - 0.3, 1 if right else -1, 0.05, 0.75, 0.48)
    S.box("#d8cfb4", 0, SW, 4.05, 4.25, 0.07)
    S.cornice("#d9cfb4", 0, SW, E - 0.2, [(0.14, 0.14), (0.26, 0.12), (0.46, 0.14)])
    S.box(BR, 0, SW, E + 0.2, E + 0.9, 0.0, 0.3, "FKLRT", always=True)
    F.lantern(W * 0.5, 4.75, 0.8)


# ------------------------------------------------------------------------------ Chertsey's Gate and its neighbours

GC, GX = (-1832.23, 35.93), (-0.8412, 0.5408)     # middle of the gate, and the lane's direction through it (away from the street)


def gate():          # B169: weatherboarded house on a stone gate with a moulded pointed arch
    Y = 6.75
    L, WD = 9.2, 9.0
    V = (0.5408, 0.8412)                                       # across the lane, toward the High Street's far end
    P = lambda u, v: (GC[0] + GX[0] * u + V[0] * v, GC[1] + GX[1] * u + V[1] * v)
    a, b = L / 2, 4.35
    F = Frame(P(-a, -b), P(-a, b), P(a, 0), Y)                 # High Street face
    B = Frame(P(a, -b), P(a, b), P(-a, 0), Y)                  # precinct face
    W = F.W
    m = W / 2
    RU, FL = "rc_rubble", "rc_flint"
    T = 4.45
    side = 1 if F.loc(P(-a, -b))[0] > m else -1                 # which way the open flank lies
    for G, face_ in ((F, 0), (B, 1)):
        o = Op(m, 3.4, -0.6, 2.75, "point", 1.75)
        G.wall(RU, 0, W, -0.6, T, [o], t=0.5, reveal="rc_ashlar")
        # three receding mouldings
        G.arch_band("rc_ashlar", o, 0.2, 0.05)
        G.arch_band("#a89a7c", o, 0.1, 0.1)
        hood = Op(m, 3.4, 1.9, 0.25, "point", 1.75)
        if not K.FAR:
            for w, y0 in ((0.12, 0.16), (0.22, 0.32)):            # inner orders step in with the depth
                i = Op(m, 3.4 - w * 2, -0.6, 2.75, "point", 1.75 - w * 0.9)
                c, d = [(o.x1, o.z0)] + o.curve() + [(o.x0, o.z0)], [(i.x1, i.z0)] + i.curve() + [(i.x0, i.z0)]
                for q in range(len(c) - 1):
                    G.f("#9c8f73" if y0 < 0.2 else "#8a7e65", [(c[q][0], y0, c[q][1]), (c[q + 1][0], y0, c[q + 1][1]), (d[q + 1][0], y0, d[q + 1][1]), (d[q][0], y0, d[q][1])])
            hb = Op(m, 3.4 + 0.44, 2.15, 0.0, "point", 1.97)
            G.arch_band("#b3a585", hb, 0.12, 0.16, foot=False)
        if not face_:                                           # flint and stone in bands on the street face
            i, z = 0, -0.3
            while z < 3.6:
                for x0, x1 in ((0.0, m - 1.95), (m + 1.95, W)):
                    if z > 2.0:                                  # keep clear of the arch's shoulders
                        cut = 0.0
                        cx = [p[0] for p in Op(m, 3.4 + 0.75, -0.6, 2.75, "point", 2.1).curve() if p[1] > z - 0.02]
                        if cx:
                            r = max(cx) - m
                            x0, x1 = (0.0, m - max(r, 0.2)) if x0 == 0.0 else (m + max(r, 0.2), W)
                        else:
                            x0, x1 = (0.0, m) if x0 == 0.0 else (m, W)
                    G.box(FL if i % 2 else "rc_ashlar", x0, x1, z, z + (0.32 if i % 2 else 0.24), 0.04 if i % 2 else 0.07, 0.0, "FLRTB")
                z += 0.32 if i % 2 else 0.24
                i += 1
    # the passage: side walls and a flat timber ceiling
    pa = 0.5
    for s in (-1, 1):
        N = Frame(P(-a + pa, s * 1.7), P(a - pa, s * 1.7), P(0, s * 4), Y)
        N.wall("rc_rubble", 0, N.W, -0.6, 4.4)
        for i in range(4):
            N.box("#7d725c", 1.0 + i * (N.W - 2) / 3 - 0.12, 1.0 + i * (N.W - 2) / 3 + 0.12, 2.2, 2.6, 0.12)
    K.face("#3a322a", [K.wpt(*p, Y + 4.35) for p in ([P(-a + pa, -1.7), P(-a + pa, 1.7), P(a - pa, 1.7), P(a - pa, -1.7)])])
    K.face("#3a322a", [K.wpt(*p, Y + 4.36) for p in ([P(-a + pa, -1.7), P(a - pa, -1.7), P(a - pa, 1.7), P(-a + pa, 1.7)])])
    # the two flanks: rubble; the open one (north-west) has two bricked-up arches
    for s in (-1, 1):
        S = Frame(P(-a, s * b), P(a, s * b), P(0, 0), Y)
        S.wall(RU, 0, S.W, -0.8, T)
        if s == -1:
            nearx = S.loc(P(-a, s * b))[0]
            d = 1 if nearx < 1 else -1
            for c, w, h, r in ((1.9, 1.7, 1.15, 0.85), (4.3, 2.2, 1.85, 1.1)):
                o = Op(nearx + d * c, w, -0.6, h + 0.6, "round")
                if not K.FAR:
                    S.f("rc_brick_worn", [(o.x0, -0.03, o.z0), (o.x1, -0.03, o.z0), (o.x1, -0.03, o.z1)] + [(x, -0.03, z) for x, z in o.curve()[1:-1]] + [(o.x0, -0.03, o.z1)])
                    S.arch_band("rc_brick_or", o, 0.3, 0.05, foot=False)
            S.box("rc_brick_worn", min(nearx, nearx + d * 6.2), max(nearx, nearx + d * 6.2), -0.6, 0.75, 0.02)
            S.quoins("rc_ashlar", nearx, -0.2, T, d, 0.05, 0.6, 0.38, 0.36)
            S.pipe(nearx + d * 7.4, 0.0, T + 0.6)
    F.quoins("rc_ashlar", W if side > 0 else 0, -0.2, T, -side, 0.05, 0.5, 0.32, 0.36)
    # the timber house: boards on all sides, jettied over the street, a gable to each end
    J = 0.4
    q = [P(-a - J, -b - 0.12), P(-a - J, b), P(a + 0.15, b), P(a + 0.15, -b - 0.12)]
    WB, E, RISE = "rc_board_brown", 7.35, 3.25
    H = Frame(q[0], q[1], P(a, 0), Y)
    H2 = Frame(q[2], q[3], P(-a, 0), Y)
    body(WB, q, Y + T, Y + E, skip=[(q[0], q[1]), (q[2], q[3])])
    # soffit under the jetty
    K.face("#cbbfa2", [K.wpt(*p, Y + T) for p in (P(-a - J, b), P(-a, b), P(-a, -b), P(-a - J, -b - 0.12))])
    K.face("#cbbfa2", [K.wpt(*p, Y + T) for p in (P(-a - J, -b - 0.12), P(-a, -b), P(-a, b), P(-a - J, b))])
    qq = quad(H, q)
    roof("rc_tile", None, qq, Y + E, RISE, "y", 0.35)
    for G in (H, H2):
        w = G.W
        ops = [Op(w * 0.27, 1.0, 5.15, 1.65), Op(w * 0.7, 1.0, 5.15, 1.65)]
        G.wall(WB, 0, w, T, E, ops, t=0.1)
        G.f(WB, [(0, 0, E), (w, 0, E), (w / 2, 0, E + RISE)])
        for o in ops:
            G.sash(o, WHITE, 2, 3, WHITE, t=0.1)
            G.frame(Op(o.cx, o.w + 0.24, o.z0 - 0.05, o.h + 0.17), WHITE, -0.005, 0.12, 0.05)
            if G is H:
                G.flowers(o.x0 - 0.08, o.x1 + 0.08, o.z0 - 0.02, 0.1)
        o = Op(w / 2, 0.85, E + 0.55, 1.05)
        if not K.FAR:
            G.rect(("rc_glass", "#ffb060"), o.x0, o.x1, o.z0, o.z1, -0.02)
            G.frame(o, WHITE, -0.02, 0.08, 0.05)
            G.bars(o, WHITE, -0.02, 1, 1)
        for x in (0.0, w):
            G.box("#3a322c", x - 0.09, x + 0.09, T, E, 0.05, 0.09)
        G.box("#3a322c", 0, w, T - 0.05, T + 0.14, 0.06)
        for s in (-1, 1):                                        # barge boards
            G.beam("#3a322c", (w / 2 + s * (w / 2 + 0.3), -0.36, E - 0.2), (w / 2, -0.36, E + RISE - 0.05), 0.2, 0.05, always=True)
    lx = m + (2.35 if side > 0 else -2.35)
    F.lantern(lx, 3.65, 0.8, 1.15)
    F.box("#a79b7e", lx - 0.45 + (0.35 if side > 0 else -0.35), lx + 0.45 + (0.35 if side > 0 else -0.35), 1.55, 2.35, 0.1)   # the stone tablet
    H.chimney("rc_brick_red", w * 0.5, 6.4, E + RISE - 0.6, E + RISE + 1.5, 0.9, 0.7, 3)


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


def low_shop():      # B176: one pale storey to the street, a tiled house behind
    Y = 6.8
    R = [(-1830.5, 56.3), (-1818.7, 50.3), (-1822.8, 42.5), (-1834.8, 48.5), (-1832.9, 51.8)]
    F = Frame(R[1], R[2], R[3], Y)
    W, D = F.W, 5.2
    f = [R[2], R[1], back(F, 0 if F.loc(R[1])[0] < 1 else W, D), back(F, W if F.loc(R[1])[0] < 1 else 0, D)]
    body("rc_render", f, Y - 1.2, Y + 3.7, skip=[(R[1], R[2])], cap="#6a6d6e")
    F.shopfront(0, W, 3.7, "#d8dad4", "#e2e1d6", [("w", 2.2), ("d", 1.05), ("w", 2.2), ("w", 2.2)], "HOMEWARES", "#5a6a78", fh=0.62, size=0.32, trim="#c4c8c4", back="#d8c8a8", mull=2)
    r = quad(F, [f[2], f[3], R[3], R[0]])
    G = Frame(r[0], r[1], r[2], Y)
    body("rc_brick_red", r, Y - 1.2, Y + 6.8, skip=[])
    roof("rc_tile", "rc_tile", r, Y + 6.8, 3.6, "y", 0.2)
    if not K.FAR:
        for x in (2.2, 6.4):
            o = Op(x, 1.0, 4.6, 1.5)
            G.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
            G.frame(o, WHITE, -0.02, 0.08, 0.05)
            G.bars(o, WHITE, -0.02, 1, 2)


def drapers():       # B177: three floors of brown brick with a dormered roof, its flank over the low shop
    Y = 6.9
    R = [(-1814.3, 60.6), (-1813.5, 60.1), (-1815.3, 56.7), (-1817.0, 53.5), (-1818.7, 50.3), (-1830.5, 56.3), (-1833.3, 57.7), (-1831.7, 60.6),
         (-1831.3, 62.1), (-1828.6, 60.9), (-1827.7, 62.7), (-1826.1, 66.1), (-1824.0, 65.1)]
    F = Frame(R[1], R[4], R[5], Y)
    BR, W, E = "rc_brick_br", F.W, 8.7
    body(BR, R, Y - 1.4, Y + E, skip=[(R[1], R[2]), (R[2], R[3]), (R[3], R[4])], cap="#6a6d6e")      # flat behind the pitched roof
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
    S = Frame(R[0], R[12], R[4], Y)          # the blank side away from the low shop
    blocked(S, "rc_brick_or", [(S.W * 0.28, 4.15, 1.0, 1.7), (S.W * 0.72, 4.15, 1.0, 1.7), (S.W * 0.72, 6.6, 1.0, 1.4)], (3.45, 8.3))


def stone_bank():    # one tall storey of pale cut stone with a great arched window and a balustrade; the same shape as in sv_roch_east.py
    # its back corner is cut off beside Deanery Gate, as the game's own walls there always were
    R = [(-1814.3, 60.6), (-1810.6, 67.7), (-1818.3, 71.7), (-1819.12, 72.11), (-1820.39, 70.25), (-1825.41, 73.66), (-1826.9, 71.2), (-1829.7, 72.6), (-1831.2, 70.8), (-1823.1, 66.9), (-1824.0, 65.1)]
    F = Frame(R[0], R[1], R[2], 7.0)
    ST, SM, W, E = "rc_stone_pale", "#dcd8ca", F.W, 5.75
    body("rc_brick_dk", R, F.y0 - 1.2, F.y0 + E, skip=[(R[0], R[1])], cap="#4a4d50")
    d, big, sq = Op(1.15, 1.05, 0.05, 2.45), Op(W * 0.52, 2.35, 1.0, 1.75, "round"), Op(W - 1.15, 1.05, 1.05, 1.75)
    ops = [d, big, sq]
    F.wall(ST if K.FAR else "#8f8877", 0, W, -0.6, E, ops, t=0.32)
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
    F.chimney("rc_brick_soot", W * 0.2, 6.5, E, E + 2.7, 1.2, 0.8, 2)


GROUPS = {
    "george": ((-1845.0, -35.0), [vaults, antiques, gap_row]),
    "castle": ((-1870.0, -35.0), [no36, florist, bank, arches]),
    "boards": ((-1855.0, -15.0), [cider_house, gift_shop, bootmaker]),
    "bistro": ((-1838.0, -14.0), [bistro]),
    "pubs": ((-1842.0, 12.0), [jolly_knight, kings_head]),
    "row": ((-1820.0, 15.0), [cafe_bar, wine_shop, fishmonger, coffee_house]),
    "gate": ((-1828.0, 42.0), [gate, tea_house, low_shop, drapers]),
    "bank": ((-1818.0, 67.0), [stone_bank]),
}


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log, data = [], {}
    jp = os.path.join(HERE, "rc_east.json")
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
                    log.append("  %s%s: %d tris" % (fn.__name__, " far" if far else "", K.tris() - n))
                if not far:
                    data[g] = {"origin": org, "signs": list(K.SIGNS), "lamps": list(K.LAMPS)}
                nm = "rc_" + g + ("_far" if far else "")
                log.append(K.export(os.path.join(MODELS, nm + ".glb"), nm))
        json.dump(data, open(jp, "w"), indent=0)
        log.append("DONE")
    except Exception:
        log.append(traceback.format_exc())
        log.append("FAILED")
    open(os.path.join(HERE, "rc_east.log"), "w").write("\n".join(log) + "\n")


main()
