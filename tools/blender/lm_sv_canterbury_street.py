# Canterbury Street, Gillingham, s 0 to 590 (metres up from the High Street): one row for every mapped house.
#   python -I lm_sv_canterbury_street.py      (in tools/blender: writes ../../assets/models/lm_sv_canterbury_street_*.glb
#                                              and lm_sv_canterbury_street.json, from which the .gd tables are made)
# Reads only this project's data (outlines, ground heights). What each house looks like comes from the written survey.
# seen: "seen" = described in the survey, "part" = only at a picture's edge, "unseen" = plain guess true to the outline.
import gzip, json, math, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lm_sv_canterbury_street_types as T
from lm_sv_canterbury_street_types import R, B, K, S, C, W, Q, G, P
ROOT = os.path.join(HERE, "..", "..")
OUT = os.path.join(ROOT, "assets", "models")

# ---------------------------------------------------------------- the project's own map
_H = {}


def ter(x, z):
    i, j = math.floor(x / 1000), math.floor(z / 1000)
    if (i, j) not in _H:
        b = gzip.decompress(open(os.path.join(ROOT, "data/terrain/h_%d_%d.bin" % (i, j)), "rb").read())
        _H[i, j] = struct.unpack("<%dh" % (len(b) // 2), b)
    h, n = _H[i, j], 201
    fx, fz = (x - i * 1000) / 5, (z - j * 1000) / 5
    a, b = min(int(fx), 199), min(int(fz), 199)
    t, u, k = fx - a, fz - b, b * n + a
    m = lambda p, q, w: p + (q - p) * w
    return 0.1 * m(m(h[k], h[k + 1], t), m(h[k + n], h[k + n + 1], t), u)


def area(r):
    return sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) / 2


BLD, ROAD, RE = [], [], {}
for tile in ("t_0_0", "t_1_0"):
    for f in json.load(open(os.path.join(ROOT, "data/tiles/%s.json" % tile))):
        p, t = f.get("p"), f.get("t", {})
        if not p:
            continue
        r = [(p[i] / 10, p[i + 1] / 10) for i in range(0, len(p), 2)]
        if "building" in t and 930 < r[0][0] < 1140 and 240 < r[0][1] < 900:
            BLD.append((r[0], abs(area(r[:-1])), r[:-1], t))
        elif t.get("name") == "Canterbury Street" and t.get("highway") == "tertiary":
            ROAD.append(r)
            for q, e in zip(r, f["e"]):
                RE[q] = e / 10
CL = [(1030.0, 277.7)]
while CL[-1][1] < 960:
    for r in ROAD:
        if math.dist(r[-1], CL[-1]) < 0.05 or math.dist(r[0], CL[-1]) < 0.05:
            CL += (r if math.dist(r[0], CL[-1]) < 0.05 else r[::-1])[1:]
            ROAD.remove(r)
            break
SS = [0.0]
for a, b in zip(CL, CL[1:]):
    SS.append(SS[-1] + math.dist(a, b))


def at(s):
    i = max(i for i in range(len(CL) - 1) if SS[i] <= s)
    L, a, b = SS[i + 1] - SS[i], CL[i], CL[i + 1]
    t = (s - SS[i]) / L
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), ((b[0] - a[0]) / L, (b[1] - a[1]) / L)


def pt(s, off, side):
    p, u = at(s)
    n = (u[1], -u[0]) if side == "E" else (-u[1], u[0])
    return (p[0] + n[0] * off, p[1] + n[1] * off)


def road_y(s):
    """Height of the carriageway at s."""
    i = max(i for i in range(len(CL) - 1) if SS[i] <= s)
    t = (s - SS[i]) / (SS[i + 1] - SS[i])
    return RE.get(CL[i], ter(*CL[i])) * (1 - t) + RE.get(CL[i + 1], ter(*CL[i + 1])) * t


def halves(p0, t, m2=None):
    """An outline cut in two at `t` along its street wall (left part, right part), for two houses mapped as one."""
    r = find(p0, m2)[2]
    d, a, b = front(r)
    F = T.Frame(a, b, (sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r)), 0.0)
    q = [(y, x) for x, y in T.ring_of(F, r)]
    back = lambda poly: [(round(F.game(x, y, 0)[0], 3), round(F.game(x, y, 0)[2], 3)) for y, x in poly]
    return back(T._clip(q, F.W * t, True)), back(T._clip(q, F.W * t, False))


def near(q):
    best = (1e9,)
    for i, (a, b) in enumerate(zip(CL, CL[1:])):
        L = math.dist(a, b)
        t = max(0, min(1, ((q[0] - a[0]) * (b[0] - a[0]) + (q[1] - a[1]) * (b[1] - a[1])) / L / L))
        c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        d = math.dist(q, c)
        if d < best[0]:
            best = (d, c, SS[i] + L * t)
    return best


def find(p0, m2=None):
    c = [b for b in BLD if math.dist(b[0], p0) < 0.06 and (m2 is None or abs(b[1] - m2) < 3)]
    assert len(c) == 1, (p0, m2, [(b[0], b[1]) for b in c])
    return c[0]


def front(r, toward=None):
    """The street wall of an outline: the nearest edge that looks at the road."""
    if area(r) < 0:
        r = r[::-1]
    best = None
    for i in range(len(r)):
        a, b = r[i], r[(i + 1) % len(r)]
        L = math.dist(a, b)
        if L < 2.4:
            continue
        m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        n = ((b[1] - a[1]) / L, -(b[0] - a[0]) / L)
        if toward:
            c = m[0] - r[0][0] - toward[0] * 0, 0
            f, d = n[0] * toward[0] + n[1] * toward[1], -(m[0] * toward[0] + m[1] * toward[1])
        else:
            d, c, _ = near(m)
            f = (n[0] * (c[0] - m[0]) + n[1] * (c[1] - m[1])) / d
        if f > 0.8 and (best is None or d < best[0]):
            best = (d, a, b)
    return best


# ---------------------------------------------------------------- outlines changed on purpose
KEEP = 5.9          # no wall nearer than this to the middle of the road: carriageway 4.25 m, then a pavement one can walk on
EXTRA_SKIP = []     # mapped outlines that are not drawn on their own any more, but must not come back as plain boxes


def cut(r):
    """An outline without the part that stands in the road or on its pavement (the game cuts its own boxes back too)."""
    for _ in range(4):
        k = [near(q) for q in r]
        m = min(k)
        if m[0] >= KEEP - 0.05:
            break
        b = [v[2] for v in k if v[0] < KEEP + 1.5]
        lo, hi = min(b), max(b)
        if hi - lo < 1:
            lo, hi = lo - 1, hi + 1
        i = min(range(len(r)), key=lambda i: k[i][0])
        side = "E" if math.dist(pt(m[2], m[0], "E"), r[i]) < math.dist(pt(m[2], m[0], "W"), r[i]) else "W"
        p, q = pt(lo, KEEP, side), pt(hi, KEEP, side)
        u = ((q[0] - p[0]), (q[1] - p[1]))
        f = lambda v: ((v[0] - p[0]) * -u[1] + (v[1] - p[1]) * u[0]) * (-1 if side == "E" else 1)
        out = []
        for a, b in zip(r, r[1:] + r[:1]):
            fa, fb = f(a), f(b)
            if fa >= 0:
                out.append(a)
            if fa * fb < 0:
                t = fa / (fa - fb)
                out.append((round(a[0] + (b[0] - a[0]) * t, 2), round(a[1] + (b[1] - a[1]) * t, 2)))
        r = [q for i, q in enumerate(out) if math.dist(q, out[i - 1]) > 0.05]
    return r


def hull(pts):
    pts = sorted(set(pts))
    c = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    out = []
    for seq in (pts, pts[::-1]):
        h = []
        for q in seq:
            while len(h) > 1 and c(h[-2], h[-1], q) <= 0:
                h.pop()
            h.append(q)
        out += h[:-1]
    return out


def outline(p0, ring, m2=None):
    b = find(p0, m2)
    BLD[BLD.index(b)] = (b[0], b[1], ring, b[3])


def join(p0, p1):
    """Two mapped outlines that are one building in the street."""
    outline(p0, hull(find(p0)[2] + find(p1)[2]))
    EXTRA_SKIP.append(p1)


join((1028.1, 305.9), (1026.9, 309.7))
join((1010.7, 360.0), (1009.4, 364.2))
join((1052.2, 796.2), (1048.0, 794.9))          # the end house stood in the road: what is left of it goes with its neighbour
EXTRA_SKIP.append((1019.6, 640.9))              # a wall and garage 1 m from the lane; the garage behind it carries the shutter
for q in ((1011.9, 356.2), (1010.7, 360.0), (1008.2, 367.9), (1006.8, 372.3), (1005.8, 375.5), (1004.2, 380.3), (1017.2, 632.7), (1023.7, 640.2), (1051.7, 659.8), (1043.0, 771.0), (1052.2, 796.2)):
    outline(q, cut(find(q)[2]))
outline((1000.2, 703.1), [q for q in find((1000.2, 703.1))[2] if q != (1012.2, 709.6)])      # 5 cm bend in the street wall


def edge(r, d):
    """The longest wall of an outline that looks towards d."""
    if area(r) < 0:
        r = r[::-1]
    e = [(math.dist(a, b), a, b) for a, b in zip(r, r[1:] + r[:1])]
    return max(v for v in e if v[0] > 1 and ((v[2][1] - v[1][1]) * d[0] - (v[2][0] - v[1][0]) * d[1]) / v[0] > 0.6 * math.hypot(*d))[1:]


# ---------------------------------------------------------------- rows
ROWS, SKIP, RINGS, INFO = [], [], [], []
REND_GREY = "#a9abad"


def h(p0, look, seen="seen", m2=None, toward=None, name="", ring=None, y=None, **k):
    ROWS.append((GROUP, p0, look, seen, m2, toward, ring, y, k))


def build_row(row):
    g, p0, look, seen, m2, toward, ring, y, k = row
    k = dict(k)
    if ring is None:
        b = find(p0, m2)
        ring, t = b[2], b[3]
    else:
        t = {}
    d, a, c = front(ring, toward)
    mid = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
    q = near(mid)
    gap = q[0] - 6.3 if not toward else 1.0      # free ground between the footway and the wall
    hr, hw, gg = float(t.get("_hr", 78)) / 10, float(t.get("_hw", 55)) / 10, float(t.get("_g", 0)) / 10
    if y is None:
        n = ((q[1][0] - mid[0]) / q[0], (q[1][1] - mid[1]) / q[0]) if not toward else toward
        y = max(ter(e[0] + n[0] * 0.4, e[1] + n[1] * 0.4) for e in (a, c)) + 0.16
        if not toward and q[0] < 9.5:
            y = max(y, road_y(q[2]) + 0.17)
    if "eaves" not in k:
        k["eaves"] = min(6.0, max(5.3, hw))
    if "ridge" not in k:
        k["ridge"] = (gg + hr - y) if gg else hr
    if k.get("kind", "x") in "x" and k["ridge"] - k["eaves"] < 1.5 and not k.get("parapet") and k.get("st", 2) == 2:
        k["ridge"] = k["eaves"] + 1.5
    if ("gf" in k and any(i[0] in ("cant", "square") for i in k["gf"]) or k.get("garden")) and "sb" not in k:
        k["sb"] = 0.0 if gap > 0.7 else 0.6
    if k.get("garden") and not isinstance(k["garden"][1], float):
        k["garden"] = (-0.02 if k["sb"] else min(max(gap, 0.6), 2.0), *k["garden"])
    solid, rec = ring, k.pop("recess", 0.0)
    if rec:                                       # the front wall one walks against stands back from the mapped line
        n = ((mid[0] - q[1][0]) / q[0] * rec, (mid[1] - q[1][1]) / q[0] * rec)
        solid = []
        for i, p in enumerate(ring):
            r = ring[(i + 1) % len(ring)]
            solid.append(p)
            if {p, r} == {a, c}:
                solid += [(p[0] + n[0], p[1] + n[1]), (r[0] + n[0], r[1] + n[1])]
    t0 = T.tris()
    T.house(ring, (a, c), y, **k)
    top = y + (k["ridge"] if k.get("kind") != "flat" else k["eaves"] + k.get("parapet", 0.0))
    return {"p0": p0, "s": round(q[2], 1), "side": "E" if (mid[0] - q[1][0]) * at(q[2])[1][1] - (mid[1] - q[1][1]) * at(q[2])[1][0] > 0 else "W",
            "look": look, "seen": seen, "ring": ring, **({"solid": solid} if rec else {}), "y": round(y, 2), "top": round(top, 2), "tris": T.tris() - t0, "group": g,
            "mid": [round(mid[0], 1), round(mid[1], 1)], "w": round(math.dist(a, c), 1), "mapped": any(math.dist(b[0], p0) < 0.06 for b in BLD)}


WALLS = []
WHITE, CREAM = "#eeeeea", "#efdfae"
BRICKST = lambda c="#8c5743": B(c)

GROUP = "e1"       # ---------------------------------- east, s 19 to 57
def e1_board(F, x0, x1, z1, ev, sb):
    F.box("#e9e6dc", x0 + 0.5, x1 - 0.5, 2.95, 3.75, 0.12, 0)
    F.text("OFFICES TO LET", (x0 + x1) / 2, 3.35, 0.135, 0.3, "#39424a", 5.5)
    F.box("#8d9194", x0 + 1.5, x0 + 3.5, 2.5, 2.62, 0.7, 0)
h((1030.7, 297.7), "3 storeys, brown-buff brick, flat roof, small casements, door hood, sign board", wall=K("#8f7654"), kind="flat", eaves=8.7, st=3, parapet=0.3,
  up=[(.14, "c1"), (.38, "c2"), (.66, "c1"), (.87, "c1")], up2=[(.14, "c1"), (.38, "c2"), (.66, "c1"), (.87, "c1")],
  gf=[("door", .29, "#7d8388", {"glazed": .7, "w": 1.5}), ("win", .7, "c4", {"h": 1.6})], plinth="#c8c5ba", extra=e1_board)
h((1028.1, 305.9), "1960s-70s brown brick shop, big black-framed glazed panel across the upper floor, long white fascia, black glazed ground floor (Oct 2018)", wall=B("#7d5f4b"), frame="#1c1d1f", sill="#1c1d1f", kind="flat", eaves=5.9, up=[(.27, "c4"), (.73, "c4")], shopf=dict(fascia="#eeeeea", text="SHOE REPAIRS", ink="#2c3034", col="#1c1d1f", parts=(("w", 2), ("w", 2), ("d", 1), ("w", 2))))
h((1025.1, 316.9), "2 storeys, 1 bay, smooth grey render, white fascia, glazed", wall=R("#a5a6a4"), eaves=5.6, roof=S("#3b3d40"), up=[(.5, "c2")], shopf=dict(fascia="#eeeeea", text="COMMUNITY ROOMS", ink="#3b4148", col="#e8e8e4"))
h((1023.7, 321.4), "cream render, purple fascia, red shutter", wall=R("#e6d5a2"), roof=S("#3b3d40"), eaves=5.5, up=[(.5, "c2")], shopf=dict(fascia="#5b3a70", text="NAILS", parts=(("s", 3), ("s", 1)), shut="#a92f2c", col="#7a2c2a"))
h((1022.2, 325.9), "cream render, tall window, white fascia, red shopfront", wall=R("#e6d5a2"), eaves=5.5, up=[(.5, "tall")], stacks=("L",), shopf=dict(fascia="#eeeeea", text="REPAIRS", ink="#8c2a28", col="#a92f2c"))
def e1_gable(F, x0, x1, z1, ev, sb):
    # end gable sheeted in black, held by battens
    if T.FAR:
        return
    r = T.ring_of(F, CUR)
    e = lambda y: T._span(r, max(y, .05))[1] + .04
    F.f("#1d1f21", [(e(0), 0, -0.9), (e(7.2), 7.2, -0.9), (e(7.2), 7.2, ev), (e(3.6), 3.6, ev + 1.4), (e(0), 0, ev)])
    for y in (0.6, 2.1, 3.6, 5.1, 6.6):
        F.beam("#6d5f4c", (e(y) + 0.03, y, 0.1), (e(y) + 0.03, y, ev + 0.2), 0.06)
h((1021.1, 329.5), "cream render, 2-over-2 casement, white fascia, red shopfront; end gable in black sheeting", wall=R("#e6d5a2"), eaves=5.5, up=[(.5, "c2")], stacks=("L",),
  shopf=dict(fascia="#eeeeea", text="GENERAL STORE", ink="#8c2a28", col="#a92f2c", parts=(("d", 1), ("w", 2))), extra=e1_gable)

GROUP = "e2"       # ---------------------------------- east, s 76 to 140
h((1011.9, 356.2), "red all-over shop front, white fascia; north gable black-sheeted", wall=R("#d5d0c2"), side=("%spaint" % P, "#24272a"), up=[(.5, "c2")], shopf=dict(fascia="#eeeeea", text="ADVICE CENTRE", ink="#8c2a28", col="#a92f2c"))
h((1010.7, 360.0), "lower one of the pair (two mapped outlines): white painted brick, white 2-light windows, grey-framed glazing, black fascia", wall=B("#e3e2dc"), up=[(.25, "c2"), (.75, "c2")], shopf=dict(fascia="#1f2124", text="RECORDS", col="#8d9194", parts=(("w", 2), ("d", 1), ("w", 2))), stacks=("R",))
h((1008.2, 367.9), "white painted brick, black shop front, red fascia, red and white panel below the window", wall=B("#e3e2dc"), up=[(.5, "c2")], shopf=dict(fascia="#a92f2c", text="BARBER", col="#1f2124", riser=.7), stacks=("L",), extra=lambda F, x0, x1, z1, ev, sb: [F.box("#c03a34" if i % 2 else "#eeeeea", x0 + .3 + .25 * i, x0 + .55 + .25 * i, .15, .55, .03, 0, "F") for i in range(8)])
def e2_steps(F, x0, x1, z1, ev, sb):
    for x in (x0 + 0.06, x1 - 0.1):
        F.box("#1b1c1e", x, x + 0.04, 0.85, 0.9, 0.0, 0.62)
        for i in range(5):
            F.box("#1b1c1e", x, x + 0.03, 0.0, 0.9, -0.02 - i * 0.14, 0.05 + i * 0.14, "FLR")
h((1006.8, 372.3), "stock brick over a basement, white flat arches and sills, black arched-glass door up steps, black railings", wall=K("#8d7a58"), eaves=5.9, sb=0.6, up=[(.5, "sash")], head="#ecebe4",
  gf=[("door", .74, "#1c1e20", {"glazed": .6, "up": .65, "arch": "round", "surround": "#ecebe4", "h": 1.9}), ("win", .28, "sash", {"z": 1.1})], stacks=("L",), extra=e2_steps)
h((1005.8, 375.5), "white render over a basement, white door up steps", wall=R(WHITE), eaves=5.9, sb=0.6, up=[(.5, "sash")], head="#d9b8ae",
  gf=[("door", .26, "#eceae4", {"up": .65, "surround": "#d9b8ae", "h": 2.0}), ("win", .74, "slim", {"z": 1.1})], extra=e2_steps)
def e2_bracket(F, x0, x1, z1, ev, sb):
    # ornate black iron bracket at the corner
    m, x = "#1b1c1e", (x0 + .15 if near(F.game(x0, 0, 0)[::2])[2] > near(F.game(x1, 0, 0)[::2])[2] else x1 - .15)
    F.beam(m, (x, 0, 4.3), (x, -.75, 4.3), .05)
    F.beam(m, (x, 0, 3.6), (x, -.6, 4.28), .04)
    F.beam(m, (x, 0, 3.95), (x, -.3, 4.28), .03)
    F.beam(m, (x, -.7, 4.3), (x, -.7, 4.0), .03)
h((1004.2, 380.3), "corner takeaway: grey-cream roughcast, flat parapet, grey fascia", wall=R("#c9c5b8"), parapet=0.6, eaves=5.5, ridge=6.7, up=[(.5, "c2")],
  shopf=dict(fascia="#7e8488", text="GRILL HOUSE", col="#9a9fa3", parts=(("w", 2), ("d", 1), ("w", 1)), riser=.3), extra=e2_bracket)
def e2_block(F, x0, x1, z1, ev, sb):
    F.box("#44709f", x0 + 0.2, x1 - 0.2, 2.62, 2.95, 0.2, 0, always=True)
    n = 5
    for i in range(n):
        a = x0 + 0.5 + (x1 - x0 - 1) / n * i
        if i != 2:
            T.shutter(F, a + 0.15, a + (x1 - x0 - 1) / n - 0.15, 0.05, 2.62, "#4f7fb8")
    F.box(B("#94735a"), x0, x1, 5.75, 5.95, 0.04, 0, "FTB")
h((1006.5, 414.8), "1970s block, 3 storeys: light brown brick over grey-brown, square white casements, blue shutters", wall=B("#a3836a"), gwall=B("#75675c"), kind="flat", eaves=9.1, st=3, parapet=0.35,
  up=[((i + .5) / 6, "c2") for i in range(6)], up2=[((i + .5) / 6, "c2") for i in range(6)], gf=[("door", .5, "#39424a", {"glazed": .7, "w": 1.6})], extra=e2_block)

GROUP = "e3"       # ---------------------------------- east, s 139 to 184
h((997.0, 416.8), "white-painted brick, canted bay with small tiled roof, navy door in a black arched surround", m2=60, wall=B("#e3e2dc"), up=[(.5, "c3")],
  gf=[("cant", .3, 1.9, {"roof": C(), "rise": .5, "nx": 0, "top": 2.6}), ("door", .8, "#23304f", {"arch": "round", "surround": "#1f2022"})], garden=(.7, R("#d8d0b8")), stacks=("L",))
h((997.0, 416.8), "white render, dark red gutter, wide dark brown timber shopfront, black tiled riser, white fascia", m2=93, wall=R(WHITE), up=[(.5, "c3")],
  shopf=dict(fascia="#eeeeea", text="FISH BAR", ink="#6e2f2a", col="#4a3226", riser=.6), stacks=("R",), stack_mat=B("#8c5743"),
  extra=lambda F, x0, x1, z1, ev, sb: F.box("#6a2623", x0, x1, ev - .16, ev - .04, .19, 0, "FTB"))
h((995.6, 423.2), "yellow stock brick, white arched heads, dormer, square stone bay, white door in arched porch", wall=K("#b99f63"), eaves=6.0, up=[(.27, "sasha"), (.75, "sasha")], head="#ecebe4", dormers=(.5,),
  gf=[("square", .32, 2.0, {"wall": Q("#d9d3c2")}), ("door", .8, "#eceae4", {"arch": "round", "surround": "#ecebe4"})], garden=(.6, K("#a8915f")), stacks=("L",))
h((994.7, 429.3), "tan render, dormer with red tile cheeks, bay with red tiled hood, white door in arched recess", wall=R("#c4a27c"), eaves=5.6, up=[(.5, "c3")], dormers=(.5,), roof=S("#4e5156"),
  gf=[("cant", .32, 2.1, {"roof": C("#94492f"), "rise": .6, "top": 2.6}), ("door", .8, "#eceae4", {"arch": "round", "surround": "#d8c3a2"})], garden=(.6, R("#c4a27c")), stacks=("R",))
_lead = {"roof": "#7d8388", "top": 2.7}
h((994.4, 434.8), "bright white render, black plinth, canted bay with flat lead hood, white door", wall=R(WHITE), plinth="#1c1d1f", eaves=5.4, up=[(.27, "sash"), (.75, "sash")],
  gf=[("cant", .32, 2.1, _lead), ("door", .8, "#eceae4", {"surround": "#dcdad2"})], stacks=("L",))
h((1006.8, 443.7), "white strip of the same row", wall=R(WHITE), plinth="#1c1d1f", eaves=5.4, up=[(.5, "sash")], gf=[("door", .5, "#eceae4", {"surround": "#dcdad2"})])
h((1006.5, 448.0), "bright white render, black plinth, canted bay", wall=R(WHITE), plinth="#1c1d1f", eaves=5.4, up=[(.5, "sash2")], gf=[("cant", .5, 2.1, _lead)], stacks=("R",))
h((1006.7, 450.6), "white strip of the same row", wall=R(WHITE), plinth="#1c1d1f", eaves=5.4, up=[(.5, "sash")], gf=[("win", .5, "sash")])
def e3_corner(F, x0, x1, z1, ev, sb):
    for z in (2.62, 5.0):
        F.box("#dedbd0", x0 + (x1 - x0) / 2 - 1.15, x0 + (x1 - x0) / 2 + 1.15, z, z + .14, .16, 0)
    for x in (x0, x1 - .35):
        F.box(R(WHITE), x, x + .35, 0, ev - .1, .07, 0, "FLR")
h((993.4, 449.5), "corner: bright white render, moulded pilasters, paired window over paired window with cornices", wall=R(WHITE), eaves=5.5, up=[(.5, "2sash")], gf=[("win", .5, "2sash", {"w": .9})], extra=e3_corner, roof=S("#45484d"), garden=(.3, .7, R("#232426")), sb=0)

GROUP = "e4"       # ---------------------------------- east, s 193 to 255
def e4_side(F, x0, x1, z1, ev, sb):
    # red arched door in the wall to Dawes Street
    if T.FAR:
        return
    F.f("#ecebe4", [(-0.03 + F_l(F, 4.4), 4.4, 0), (-0.03 + F_l(F, 3.2), 3.2, 0), (-0.03 + F_l(F, 3.2), 3.2, 2.5), (-0.03 + F_l(F, 4.4), 4.4, 2.5)])
    F.f("#a02d2a", [(-0.05 + F_l(F, 4.25), 4.25, 0), (-0.05 + F_l(F, 3.35), 3.35, 0), (-0.05 + F_l(F, 3.35), 3.35, 2.1), (-0.05 + F_l(F, 3.8), 3.8, 2.4), (-0.05 + F_l(F, 4.25), 4.25, 2.1)])
def F_l(F, y):
    """The left end of the outline of the house now being built, at depth y."""
    s = T._span(T.ring_of(F, CUR), y)
    return s[0]
_st = {"cornice": .24, "top": 2.75}
def stucco(c, door, arch, l=True, **k):
    f = [(.27, "sash"), (.76, "sash")]
    return dict(wall=R(c), up=f, gf=[("cant", .31, 2.1, dict(_st)), ("door", .82, door, {"arch": "round", "surround": arch})], roof=S("#4c4f54"), string="#dedbd0", **k)
h((994.9, 469.8), "corner of Dawes Street: white, red arched side door, group of brick stacks", "part", **stucco(WHITE, "#eceae4", "#dedbd0", stacks=("L", "R"), garden=(.6, R("#d9d6cc")), extra=lambda *a: e4_side(*a)))
h((1011.6, 469.1), "white-painted brick, arched sashes, canted bay with cornice, white arched door", wall=B("#e6e5df"), up=[(.27, "sasha"), (.76, "sasha")], stacks=("R",),
  gf=[("cant", .31, 2.1, dict(_st)), ("door", .82, "#eceae4", {"arch": "round", "surround": "#dedbd0"})], garden=(.6, B("#8a6a58")))
h((995.6, 474.7), "the same, one sash replaced by a wide casement", wall=B("#e6e5df"), up=[(.5, "c3")], stacks=("R",),
  gf=[("cant", .31, 2.1, dict(_st)), ("door", .82, "#eceae4", {"arch": "round", "surround": "#dedbd0"})], garden=(.6, B("#8a6a58")))
h((996.3, 480.3), "cream stucco, raised quoins at the left, white door in a black arch", quoin=("#ddd3b8", "L"), **stucco("#e6dcc0", "#eceae4", "#1f2022", stacks=("R",), garden=(.6, B("#8a5140"))))
h((996.8, 484.4), "the same in white with black trim", quoin=("#2a2b2d", "L"), **stucco(WHITE, "#eceae4", "#1f2022", garden=(.6, R("#dedbd0"))))
h((997.4, 489.1), "white upper floor, grey horizontal boarded ground floor, black door, white window", wall=R("#e9e8e2"), gwall=W("#8b9093"), up=[(.3, "sash"), (.74, "sash")], gf=[("win", .34, "c3"), ("door", .82, "#1f2022")], stacks=("R",), roof=S("#4c4f54"))
h((1006.7, 492.7), "low half of a wide white painted brick house: attic with brown-clad dormers, black toothed quoins, 4-light window, central white door in a black arch", wall=B("#e6e5df"), roof=S("#4c4f54"), eaves=5.8, ridge=9.0, head="#1f2022", plinth="#1f2022", dormers=((.5, "#54443a"),), quoin=("#1f2022", "L"), up=[(.28, "sash2"), (.88, "sash2")], gf=[("win", .34, "c4", {"h": 1.4}), ("door", .88, "#eceae4", {"arch": "round", "surround": "#1f2022"})], garden=(.6, B("#7d5f4b"), "#1b1c1e"), stacks=("L",))
h((1015.8, 498.2), "high half of the same house: canted bay with black cornice", wall=B("#e6e5df"), roof=S("#4c4f54"), eaves=5.8, ridge=9.0, head="#1f2022", plinth="#1f2022", dormers=((.5, "#54443a"),), quoin=("#1f2022", "R"), up=[(.6, "sash2")], gf=[("cant", .58, 2.2, {"trim": "#1f2022", "top": 2.75})], garden=(.6, B("#7d5f4b"), "#1b1c1e"), stacks=("R",))
h((999.4, 503.6), "stone-white house, black quoins, white canted bay, arched door", quoin=("#1f2022", "LR"), **stucco("#e2ddcf", "#eceae4", "#1f2022", stacks=("R",), garden=(.6, R("#dedbd0"))))
h((1001.0, 513.8), "yellow-ochre stucco, square bay with grey cornice, arched entrance", wall=R("#dcc07c"), up=[(.27, "sash"), (.76, "sash")], stacks=("R",), string="#b9bbb8",
  gf=[("square", .31, 2.1, {"cornice": .24, "top": 2.75}), ("door", .82, "#eceae4", {"arch": "round", "surround": "#efe6c6"})], garden=(.6, R("#d5c594")))
h((1020.7, 520.2), "corner of Lawrence Street: white render, two 3-part windows, full-width red shopfront, red and blue fascia", wall=R(WHITE), up=[(.26, "c3"), (.74, "c3")], stacks=("L",), roof=S("#4c4f54"),
  shopf=dict(fascia="#b32a2a", text="CHICKEN & PIZZA", col="#b32a2a", parts=(("w", 2), ("d", 1), ("w", 2), ("w", 2), ("d", 1), ("w", 1.5))),
  extra=lambda F, x0, x1, z1, ev, sb: F.box("#26468c", x0, x1, z1 - .06, z1 + .3, .21, 0, "FTB", always=True))

GROUP = "e5"       # ---------------------------------- east, s 259 to 322
_a, _b = halves((1005.2, 540.4), .52)
def e5_side(F, x0, x1, z1, ev, sb):
    # Lawrence Street side: a shutter, a short brick wall and a railing
    if T.FAR:
        return
    G_ = flank(CUR, *edge(CUR, (.1, -1)), F)
    H = flank(CUR, (1003.7, 530.1), (1008.7, 529.4), F)       # the part next to the street, where it can be seen
    T.shutter(H, H.W * .5 - 1.1, H.W * .5 + 1.1, .05, 2.5, "#4a4e52", -.02)
    a, b = .4, G_.W - .4
    G_.box(B("#7d5f4b"), a, b, -.6, .55, .7, -.5, "FKLRT")
    for z in (.8, 1.05):
        G_.box("#1b1c1e", a, b, z, z + .04, .62, -.58, "FKTB")
    for i in range(4):
        x = a + .03 + (b - a - .1) * i / 3
        G_.box("#1b1c1e", x, x + .04, .5, 1.09, .62, -.58, "FKLR")
h((1005.2, 540.4), "corner of Lawrence Street: dark red hung tiles over a red front, white side wall", ring=_a, wall=C("#7d3a2e"), side=R(WHITE), eaves=5.4, ridge=7.3, up=[(.3, "slim"), (.72, "slim")], stacks=(.5,), roof=S("#45484d"),
  shopf=dict(fascia="#a92f2c", text="SPICE HOUSE", col="#a92f2c", parts=(("w", 2), ("d", 1))), extra=e5_side)
h((1005.2, 540.4), "cream render over dark grey shutters, brown window, white fascia", ring=_b, wall=R(CREAM), eaves=5.4, ridge=7.3, frame="#5d4030", up=[(.5, "c2")], roof=S("#45484d"),
  shopf=dict(fascia="#eeeeea", col="#e6e4dc", parts=(("s", 2), ("s", 2)), shut="#4a4e52"))
h((1005.8, 544.3), "dark red hung tiles upstairs, blue timber shop front and fascia", wall=C("#7d3a2e"), up=[(.5, "sash")], stacks=("R",), shopf=dict(fascia="#2f5f9e", text="FRAMES", col="#2f5f9e"))
h((1006.5, 549.6), "dark red hung tiles upstairs, white-fascia grocery with a small awning", wall=C("#7d3a2e"), up=[(.28, "sash"), (.74, "sash")], shopf=dict(fascia="#eeeeea", text="GROCER", ink="#3b5a44", col="#e4e0d4", awning="#6f8f6a"))
h((1007.2, 554.4), "dark red hung tiles upstairs, grey-white ground floor with two black arched openings, low block wall", wall=C("#7d3a2e"), gwall=R("#d6d7d5"), up=[(.28, "sash"), (.74, "sash")], stacks=("R",), garden=(.6, R("#c9c8c2")), gf=[("win", .32, "sasha", {"w": 1.2}), ("door", .78, "#1f2022", {"arch": "round", "surround": "#1f2022"})])
h((1007.6, 557.3), "cream render, tall white window, white arched door, low cream wall", wall=R(CREAM), up=[(.5, "tall")], garden=(.6, R(CREAM)), gf=[("win", .26, "slim"), ("door", .74, "#eceae4", {"w": .85, "arch": "round", "surround": "#efe6cc"})])
h((1007.1, 562.2), "yellow stock brick, white windows, dark brown shop front with fascia", wall=K("#b99f63"), up=[(.28, "sash"), (.74, "sash")], stacks=("R",), shopf=dict(fascia="#3c2a20", text="UPHOLSTERY", col="#4a3226"))
h((1007.9, 566.9), "cream render, white canted oriel, orange-brown timber shop front", wall=R(CREAM), up=[(.5, "oriel", 2.2, {"roof": S(), "rise": .4, "wall": "#eeeeea"})], stacks=("R",), shopf=dict(fascia="#a5622f", text="JOINERY", col="#b0703a"))
_blk = dict(fascia="#1b1c1e", col="#26282b", back="#4a4038")
h((1016.4, 570.4), "white render, one long black fascia, dark glazed front", m2=60, wall=R("#e9e6dc"), up=[(.5, "c2")], roof=S("#6d7074"), shopf=dict(parts=(("w", 2), ("w", 2)), **_blk))
def gfc_front(F, x0, x1, sb):
    """GFC, the invented chicken shop: here only its glass, and the plain front seen from far away; sign, frames, counter and all
    else are scripts/gfc_shop.gd. The ground floor stands 1 m back under the upper storey (row option recess, for collision)."""
    if not T.FAR:
        for a, b, z0, z1 in ((.04, 3.45, .5, 2.32), (3.5, 5.0, .24, 2.33), (5.05, F.W - .04, .5, 2.32)):
            F.rect(P + "clear", a, b, z0, z1, 1.0)
        F.rect(R("#e9e6dc"), x0, x1, 2.42, 3.1, .02)
        return
    F.box("#d0101c", x0, x1, 2.42, 3.42, .2, 0, "FLRTB", always=True)
    F.rect("#f6f2ea", 3.2, 4.95, 2.72, 3.3, -.22)            # the letters and the roundel, as spots
    F.rect("#f6f2ea", 1.2, 2.24, 2.55, 3.5, -.22)
    F.rect("#f6b81f", 1.4, 2.04, 2.7, 3.35, -.23)
    F.rect("#d0101c", x0, x1, -.9, .45, 1.0)
    F.rect((P + "inside", "#d9b98c"), x0, x1, .45, 2.42, 1.0)
    F.rect("#5a5552", x0, x1, 2.42, 3.1, .02)
    F.f("#e9e6dc", [(x0, 0, -.9), (x0, 1.0, -.9), (x0, 1.0, 2.42), (x0, 0, 2.42)])
    F.f("#e9e6dc", [(x1, 1.0, -.9), (x1, 0, -.9), (x1, 0, 2.42), (x1, 1.0, 2.42)])
    F.f("#8d8a86", [(x0, 0, -.08), (x1, 0, .09), (x1, 1.0, .09), (x0, 1.0, -.08)])
def e5_lights(F, x0, x1, z1, ev, sb):
    for x in (.3, .7):
        a = x0 + (x1 - x0) * x
        F.f((P + "glass", "#000000"), [(a - .4, 1.2, ev + .78), (a + .4, 1.2, ev + .78), (a + .4, 2.0, ev + 1.25), (a - .4, 2.0, ev + 1.25)])
h((1016.4, 570.4), "white render, grey pitched roof with rooflights, GFC below: red sign, front one metre back", m2=66, wall=R("#e9e6dc"), up=[(.25, "c2"), (.75, "c2")], roof=S("#6d7074"), eaves=5.4, ridge=7.6, extra=e5_lights,
  shopf=dict(own=gfc_front), recess=1.0)
h((1010.5, 580.1), "last part grey-white, single window, the same black fascia", wall=R("#d9dadb"), up=[(.25, "c2")], roof=S("#6d7074"), eaves=5.4, ridge=7.3, shopf=dict(parts=(("w", 2), ("w", 2), ("d", 1), ("p", 1.4)), **_blk))

GROUP = "e6"       # ---------------------------------- east, s 337 to 445
def e6_minaret(F, x0, x1, z1, ev, sb):
    F.box(Q("#d9d3c2"), x0 + .3, x1 - .3, 2.75, 3.2, .06, 0, "FTB", always=True)
    c = x0 + (x1 - x0) * .5
    F.cyl("#f0f0ec", c, .8, ev, ev + 1.9, .28, .22, 8, always=True)
    F.cyl("#f0f0ec", c, .8, ev + 1.3, ev + 1.42, .42, .42, 8)
    F.cyl("#f0f0ec", c, .8, ev + 1.9, ev + 2.6, .27, .0, 8, always=True)
    # the long white side: coping, down pipes and a row of small windows (their number is a guess)
    for d in ((-.65, -.76), (.65, .76)):
        a, b = edge(CUR, d)
        H = flank(CUR, a, b, F)
        H.box("#d8d4c8", 0, H.W, ev - .12, ev + .1, .08, .2, always=True)
        for i in range(5):
            x = H.W * (i + .5) / 5
            white_win(H, x, 3.7, .75, 1.0)
            if d[1] < 0:
                white_win(H, x, 1.0, .75, 1.0)
        for x in (H.W * .2, H.W * .6):
            H.box("#8d9194", x, x + .09, -.6, ev - .1, .1, 0, "FLR")
h((1017.2, 632.7), "green glazed tiles, 2 storeys, 2 bays, small white windows, stone name band, tiny white minaret; white long side", wall=(P + "paint", "#2f6b52"), side=R(WHITE), kind="flat", eaves=6.4, parapet=.3,
  up=[(.27, "c1"), (.73, "c1")], gf=[("win", .27, "c1"), ("door", .73, "#2a4a3c", {"w": 1.3})], extra=e6_minaret)
h((1023.7, 640.2), "one-storey red brick garage", wall=B("#8d4f3d"), kind="flat", eaves=3.1, parapet=.2, gf=[], shopf=dict(top=3.1, fascia="#3a3d40", col="#8d9194", wall=B("#8d4f3d"), parts=(("p", 1), ("s", 3), ("p", 2)), shut="#4f7fb8"),
  extra=lambda F, x0, x1, z1, ev, sb: [T._walls(F, T.ring_of(F, REAR_STRIP), -4.0, 4.9, R("#c9cccd"), cap=G("#6b6c6c"))])
REAR_STRIP = [(1027.7, 629.4), (1059.0, 598.0), (1062.0, 601.4), (1050.3, 612.1), (1030.3, 630.9)]     # mapped with the garage; begun behind the yard
def e6_row(F, x0, x1, z1, ev, sb):
    # the high end of the row has a blue front
    a = x1 - (x1 - x0) * .3
    m = "#2f5fa0"
    F.box(m, a, x1, 2.38, 3.08, .19, 0, always=True)
    for x in (a, x1 - .2):
        F.box(m, x, x + .2, -.3, 2.4, .07, 0, "FLR", always=True)
    F.box(m, a, x1, -.3, .5, .05, 0, "FT", always=True)
    # side to the yard: pale grey, plain windows, a metal stair up to a door
    H = flank(CUR, *edge(CUR, (-.6, -.79)), F)
    n = int(H.W / 3.4)
    for i in range(n):
        for z in (1.0, 3.6):
            if z > 3 or i not in (2, 3):
                white_win(H, H.W * (i + .5) / n, z, 1.0, 1.15)
    if T.FAR:
        return
    t = 1 if near(H.game(0, 0, 0)[::2])[0] < near(H.game(H.W, 0, 0)[::2])[0] else -1
    X = lambda v: v if t > 0 else H.W - v
    g_, top, L0, L1 = "#5d6267", 2.75, 7.0, 11.0
    H.box("#4a4e52", min(X(L1), X(L1 + 1.5)), max(X(L1), X(L1 + 1.5)), top, top + .08, 1.05, 0, "FLRTB")
    H.box("#39424a", X(L1 + .75) - .45, X(L1 + .75) + .45, top + .08, top + 2.1, .05, 0, "FLRT")
    for i in range(13):
        x, z = X(L0 + (L1 - L0) * (i + .5) / 13), top * (i + 1) / 13
        H.box("#6b7075", x - .15, x + .15, z - .05, z, 1.0, -.15, "FLRTB")
    for y in (-.15, -1.0):
        H.beam(g_, (X(L0), y, .0), (X(L1), y, top - .05), .06, .18)
    H.beam(g_, (X(L0), -1.0, 1.0), (X(L1), -1.0, top + 1.0), .05)
    H.beam(g_, (X(L1), -1.0, top + 1.0), (X(L1 + 1.5), -1.0, top + 1.0), .05)
    for v, z in ((L0, 0), ((L0 + L1) / 2, top / 2), (L1, top), (L1 + 1.45, top)):
        H.beam(g_, (X(v), -1.0, z if v < L1 else -.6), (X(v), -1.0, z + 1.0), .05)
h((1051.7, 659.8), "white 2-storey row, long black-framed shop front, then a blue front; pale grey rear", wall=R(WHITE), side=R("#c9cccd"), up=[(.12, "c2"), (.38, "c2"), (.63, "c2"), (.88, "c2")], eaves=5.3, ridge=7.3, depth=26,
  shopf=dict(fascia="#1f2124", text="PET SUPPLIES", col="#1f2124", parts=(("w", 2), ("w", 2), ("d", 1), ("w", 2), ("d", 1), ("w", 2))), extra=e6_row)
# corner of Trafalgar Street: described in the survey but not in the map; the outline is assumed inside the empty plot
def e6_dutch(F, x0, x1, z1, ev, sb):
    c, w = (x0 + x1) / 2, x1 - x0
    # curved gable
    n = 6
    pr = [(w / 2, 0), (w / 2, .5)] + [(w / 2 - 1.15 * math.sin(i / n * math.pi / 2), 1.65 - 1.15 * math.cos(i / n * math.pi / 2)) for i in range(1, n + 1)] + \
         [((w / 2 - 1.15) * math.cos(i / n * math.pi / 2), 1.65 + 1.1 * math.sin(i / n * math.pi / 2)) for i in range(1, n + 1)]
    pts = [(c + a, ev + b) for a, b in pr] + [(c - a, ev + b) for a, b in pr[-2::-1]]
    for (a, b), (a2, b2) in zip(pr, pr[1:]):
        F.f(R(WHITE), [(c - a, -.02, ev + b), (c + a, -.02, ev + b), (c + a2, -.02, ev + b2), (c - a2, -.02, ev + b2)] if a2 > .01 else [(c - a, -.02, ev + b), (c + a, -.02, ev + b), (c, -.02, ev + b2)])
        F.f(R(WHITE), [(c + a, .3, ev + b), (c - a, .3, ev + b), (c - a2, .3, ev + b2), (c + a2, .3, ev + b2)] if a2 > .01 else [(c + a, .3, ev + b), (c - a, .3, ev + b), (c, .3, ev + b2)])
        for q in (1, -1):
            e = [(c + q * a, -.06, ev + b), (c + q * a, .34, ev + b), (c + q * a2, .34, ev + b2), (c + q * a2, -.06, ev + b2)]
            F.f("#d8d4c8", e if q > 0 else e[::-1])
    for z in (2.85, 5.6, 8.2):
        F.box(Q("#d8d0bc"), x0, x1, z, z + .18, .07, 0, "FTB", always=True)
    H = flank(CUR, *edge(CUR, (0, -1)), F)        # Trafalgar Street side: small windows on three floors
    for i in range(4):
        for z in (1.1, 3.9, 6.5):
            white_win(H, H.W * (i + .5) / 4, z, .7, .95)
h((1038.6, 692.6), "3 storeys: white curved (Dutch) gable, 2 bays, stone bands, French door; new yellow brick side with small windows, dark mansard. OUTLINE ASSUMED: not in the map",
  ring=[(1038.6, 692.6), (1038.0, 699.6), (1050.0, 697.3), (1050.8, 689.6)], wall=R(WHITE), side=K("#c4ab70"), eaves=8.3, ridge=10.3, st=3, kind="mansard", roof=S("#3e4146"), depth=11, up=[(.27, "sash2"), (.73, "sash2")],
  up2=[(.27, "sash2"), (.73, "sash2")], gf=[("win", .27, "sash2"), ("door", .73, "#eceae4", {"w": 1.3, "glazed": .75})], extra=e6_dutch)

GROUP = "e7"       # ---------------------------------- east, s 452 to 590
_n = lambda dx, dz: (dx / math.hypot(dx, dz), dz / math.hypot(dx, dz))
N_COP, S_WAT = _n(0.29, -0.957), _n(-0.29, 0.957)
def e7_wall(F, x0, x1, z1, ev, sb):
    # garden wall in line with the gable: from the back of the house to the footpath at s 478
    a, b = (1028.6, 730.6), (1027.4, 740.2)
    gwall(a, b, 2.2, R("#a9b6c2"), "#1f2022")
def gwall(a, b, ht, mat, cap="#b8b2a4", th=.22, step=4.0, lift=0.0, piers=None):
    """A free-standing wall between two game points, stepping with the ground."""
    L = math.dist(a, b)
    n = max(1, int(L / step + .5))
    u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    for i in range(n):
        p, q = (a[0] + u[0] * L * i / n, a[1] + u[1] * L * i / n), (a[0] + u[0] * L * (i + 1) / n, a[1] + u[1] * L * (i + 1) / n)
        y0 = (ter(*p) + ter(*q)) / 2 + lift
        F = T.Frame(p, q, (p[0] - u[1] * 5, p[1] + u[0] * 5), y0)
        F.box(mat, 0, F.W, -.8, ht, 0, th, "FKLR", always=True)
        F.box(cap, -.03, F.W + .03, ht, ht + .08, .04, th + .04, "FKLRTB", always=True)
        if piers:
            F.box(piers, -.02, .45, -.8, ht + .2, .09, th + .09, "FKLRT", always=True)
    WALLS.append([a, b, min(ter(*a), ter(*b)) - .5, max(ter(*a), ter(*b)) + ht])
h((1030.4, 722.5), "end house of the Copenhagen Road row: light blue-grey rendered gable, long painted garden wall with black coping", toward=N_COP, wall=R("#e4e2da"), side=R("#b3bfca"), up=[(.5, "c2")], stacks=("R",), ridge=8.4,
  gf=[("win", .3, "c2"), ("door", .8, "#36455c", {"surround": "#ecebe4"})], extra=e7_wall)
def e7_parade(F, x0, x1, z1, ev, sb):
    for i, c in enumerate(("#3f7a52", "#e4e4e0", "#e4e4e0")):
        a, b = x0 + (x1 - x0) / 3 * i, x0 + (x1 - x0) / 3 * (i + 1)
        T.shop(F, a + .3, b - .05, fascia="#eeeeea", text=("GREENGROCER", "LAUNDRY", "TYRES & PARTS")[i], ink="#39424a", col="#dcdad2", parts=(("s", 3), ("s", 1.2), ("s", 3)), shut=c if i == 0 else "#d4d5d3", wall=B("#85584a"))
        T.Fq(F, B("#6e4436"), a, 3.1, ev + .5, 1, 0)
    T.Fq(F, B("#6e4436"), x1, 3.1, ev + .5, -1, 0)
    F.box(Q("#cfc8b4"), x0, x1, ev - .05, ev + .25, .28, 0, always=True)
h((1043.0, 771.0), "1930s parade: red-brown brick, stone cornice and parapet, brick quoins, 3 windows a unit, shutters under white fascias", wall=B("#85584a"), kind="flat", eaves=6.4, parapet=.9, coping=Q("#cfc8b4"),
  up=[((i + .5) / 9, "c2") for i in range(9)], gf=[], extra=e7_parade)
for i, (p0, wc, q, d) in enumerate((((1052.2, 796.2), "#ebe9e2", "#1f2022", "#23304f"), ((1056.3, 797.5), WHITE, "#1f2022", "#eceae4"),
                              ((1060.5, 798.8), "#e9e6dc", "#c9a94e", "#5d2f2c"), ((1064.6, 800.1), WHITE, "#1f2022", "#eceae4"), ((1068.8, 801.4), "#ebe9e2", "#c9a94e", "#3b4a5c"))):
    h(p0, "white bay-window terrace, brown tile roof, contrasting quoins" + (", ornamental block wall" if i == 0 else ""), "seen" if i < 2 else "part", toward=S_WAT, wall=R(wc), roof=C("#6b4a3a"), quoin=(q, "R" if i % 2 else "L"), eaves=5.5, ridge=8.0,
      up=[(.5, "c3")], gf=[("cant", .36, 1.9, {"top": 2.7}), ("door", .84, d, {"surround": q})], stacks=("R",) if i % 2 else (), sb=0.0, garden=(1.5, .8, R("#e6e5df")))
# south side of the Waterloo Road corner: seen, but not in the map; both outlines are assumed
_q = [pt(566, 12.5, "E"), pt(580, 12.5, "E"), pt(580, 19.5, "E"), pt(566, 19.5, "E")]
h(tuple(round(v, 1) for v in _q[0]), "one-storey white flat-roofed building, 5 grey roller shutters, behind an open forecourt. OUTLINE ASSUMED: not in the map", ring=_q, wall=R(WHITE), kind="flat", eaves=3.4, parapet=.25,
  shopf=dict(top=3.1, fascia="#e4e4e0", col="#dcdad2", wall=R(WHITE), parts=(("s", 1),) * 5, shut="#8d9194"))
_q = [pt(580.6, 6.6, "E"), pt(587.4, 6.6, "E"), pt(587.4, 14.0, "E"), pt(580.6, 14.0, "E")]
h(tuple(round(v, 1) for v in _q[0]), "cream render pair, 3 upper windows, shallow eaves, navy and white doors on the pavement. OUTLINE ASSUMED: not in the map", ring=_q, wall=R(CREAM), eaves=5.4, ridge=7.4, up=[(.17, "c2"), (.5, "c2"), (.83, "c2")],
  gf=[("win", .15, "c2"), ("door", .38, "#23304f"), ("door", .62, "#eceae4"), ("win", .85, "c2")], stacks=("L",))

GROUP = "w1"       # ---------------------------------- west, s 58 to 116
def w1_gable(F, x0, x1, z1, ev, sb):
    w = x1 - x0
    F.box("#1b1c1e", x0 + w * .56, x0 + w * .94, 0, 1.75, .02, 0, "F", always=True)
    for x in (.62, .75, .88):
        F.box("#33261f", x0 + w * x - .3, x0 + w * x + .3, 0, 1.9, .03, 0, "F")
h((1002.8, 342.4), "church centre: dark red-brown brick, tall steep gable to the street, one square white window, two wide low segmental arches (left glazed, right an open porch), long wing behind", wall=B("#7a4436"), kind="y", eaves=5.4, depth=30, ridge=9.4,
  up=[(.5, "sq")], roof=S("#54575c"), extra=w1_gable, gf=[("win", .25, "sasha", {"w": 2.9, "h": 1.5, "z": .35}), ("win", .75, "sasha", {"w": 2.9, "h": 1.75, "z": .05})])
h((1001.7, 347.0), "white painted render, parapet, paired windows, white fascia, grey shutter, brown door", wall=R("#e6e4dc"), kind="flat", eaves=6.6, parapet=.5, up=[(.3, "slim"), (.7, "slim")], shopf=dict(fascia="#eeeeea", text="CLOTHING", ink="#3b4148", parts=(("d", 1, "#5a3a28"), ("s", 3)), shut="#8d9194"))
for i, (p0, m2, a, tx, sh, fa) in enumerate((((1000.5, 351.3), 110, "", "HOT FOOD", "#6d2a2e", "#26282b"), ((999.6, 355.0), 106, "", "SWEETS", "#26282b", "#33262a"), ((998.6, 358.6), 146, "", "DINER", "#6d2a2e", "#26282b"))):
    h(p0, "3-storey pale cream render block, quoin strips, maroon or black shutters, dark fascia", m2=m2, wall=R("#ecdfb4"), st=3, kind="flat", eaves=8.6, parapet=.25, up=[(.27, "c2h"), (.73, "c2h")], up2=[(.27, "c2h"), (.73, "c2h")],
      quoin=("#d2c8aa", "LR"), shopf=dict(fascia=fa, text=tx, parts=(("s", 3), ("s", 1.1)), shut=sh, col="#cfc6ac"))
h((998.6, 358.6), "3 storeys, maroon hung tile, flat eaves, red awning", m2=96, wall=W("#6b3436"), st=3, kind="flat", eaves=8.5, parapet=.15, up=[(.27, "c1"), (.73, "c1")], up2=[(.27, "c1"), (.73, "c1")], coping="#3a2a2b",
  shopf=dict(fascia="#a92f2c", text="BUTCHER", awning="#a92f2c", col="#e6e4dc", parts=(("w", 2), ("d", 1), ("w", 1.2))))
h((996.0, 366.8), "3 storeys, maroon boarding, bright blue pub-type front", wall=W("#6b3436"), st=3, kind="flat", eaves=8.3, parapet=.15, up=[(.27, "c1"), (.73, "c1")], up2=[(.27, "c1"), (.73, "c1")], coping="#3a2a2b",
  shopf=dict(fascia="#3f76b4", text="BAR", ink="#f0ece0", col="#3f76b4", riser=.8, parts=(("d", 1), ("w", 2))))
h((994.7, 371.0), "cream render, parapet, one white window, black and gold fascia", wall=R(CREAM), parapet=.5, eaves=5.5, ridge=6.6, up=[(.5, "c2")], shopf=dict(fascia="#1b1c1e", text="BEAUTY", ink="#d1a94c", col="#26282b"))
h((985.4, 372.4), "cream render, parapet, oriel with small tiled hood, dark grey corner shopfront", wall=R(CREAM), parapet=.5, eaves=5.5, ridge=6.6, up=[(.5, "oriel", 1.9, {"roof": C(), "rise": .4, "wall": "#eeeeea"})], shopf=dict(fascia="#3f4448", text="DENTURES", col="#4a4f54"))
def w1_box(F, x0, x1, z1, ev, sb):
    F.box(R("#8f9396"), x0 + .8, x1 - .4, ev, ev + 2.3, -1.6, 7.0, "FKLRT", always=True)
h((976.0, 382.0), "one-storey brown brick with a raised grey box behind", wall=B("#7d5f4b"), kind="flat", eaves=3.9, parapet=.2, gf=[("door", .2, "#39424a"), ("win", .65, "c2h", {"z": 1.3})], extra=w1_box)

GROUP = "w2"       # ---------------------------------- west, s 125 to 173
h((986.7, 402.6), "corner: low 2 storeys, white render, long low roof, brown timber upper window, red fascia, brown timber front", wall=R(WHITE), roof=S("#6b6156"), eaves=4.9, ridge=7.0, up=[(.5, "c2", )], frame="#5d4030",
  shopf=dict(fascia="#a92f2c", text="KITCHEN", col="#5d4030", top=2.9))
h((971.7, 402.7), "white-painted brick, dark quoins, arched sash, wide 4-light bow, white arched door", wall=B("#e6e5df"), quoin=("#2f3134", "LR"), up=[(.5, "sasha")], garden=(.8, R(WHITE), "#1b1c1e"), sb=0,
  gf=[("cant", .66, 2.2, {"d": .4, "nx": 1}), ("door", .2, "#eceae4", {"arch": "round", "surround": "#2f3134"})])
h((972.5, 408.0), "yellow-cream render, solar panels, moulded window heads, white arched door", wall=R("#e6d3a0"), up=[(.5, "sash2")], head="#efe6c6", garden=(.8, R("#cdb67e"), "#1b1c1e"), sb=0,
  gf=[("win", .68, "sash2"), ("door", .2, "#eceae4", {"arch": "round", "surround": "#efe6c6"})],
  extra=lambda F, x0, x1, z1, ev, sb: [F.f("#16202e", [(a, y, ev + .12 + .47 * y), (a + .85, y, ev + .12 + .47 * y), (a + .85, y + 1.3, ev + .12 + .47 * (y + 1.3)), (a, y + 1.3, ev + .12 + .47 * (y + 1.3))]) for a in (x0 + .5, x0 + 1.4, x0 + 2.3, x0 + 3.2) for y in (.5, 1.9)] if not T.FAR else None)
h((971.0, 407.7), "bright pink render, display window with yellow panels, pink arched door", wall=R("#e79bb4"), up=[(.5, "c2")], stacks=("L",), garden=(.5, B(), "#1b1c1e"), sb=0,
  gf=[("win", .64, "c3", {"z": .7, "h": 1.5}), ("door", .17, "#d9809c", {"arch": "round", "surround": "#efc3d0"})],
  extra=lambda F, x0, x1, z1, ev, sb: F.box("#e2c04a", x0 + (x1 - x0) * .64 - .9, x0 + (x1 - x0) * .64 + .9, .35, .7, .03, 0, "FT"))
W984 = find((984.0, 415.3))[2]
h((980.9, 436.6), "white render, 3-light window, dark fascia, brown-red shutter", wall=R(WHITE), eaves=5.3, ridge=7.6, up=[(.25, "c3"), (.75, "c3")], shopf=dict(fascia="#2c3034", text="CARPETS", parts=(("s", 3), ("d", 1), ("s", 3)), shut="#7d3a30", col="#dcdad2"))
h((980.4, 440.6), "white render, brown-framed window, red fascia, steps", wall=R(WHITE), frame="#5d4030", up=[(.5, "c2")], shopf=dict(fascia="#b32a2a", text="GAMES", col="#6a4a38", parts=(("w", 2), ("d", 1))))
h((965.8, 438.6), "tan render, arched white windows, white arched door up steps, low brick wall", wall=R("#c4a27c"), up=[(.5, "sasha")], garden=(.6, B()), sb=0, gf=[("win", .68, "sasha"), ("door", .22, "#eceae4", {"arch": "round", "up": .35, "surround": "#e6d8c0"})])

GROUP = "w3"       # ---------------------------------- west, s 172 to 238
_or = lambda c="#eeeeea", rise=.55, w=2.0: [(.5, "oriel", w, {"roof": S(), "rise": rise, "wall": c, "trim": "#dedbd0"})]
h((980.3, 448.6), "peach render, oriel with moulded cornice, wide window and white door where a shop was", wall=R("#e8bfa0"), up=_or(rise=0), stacks=("L",), garden=(.6, R("#dcb394")), sb=0, gf=[("win", .64, "c4", {"w": 2.1, "z": .6, "h": 1.7}), ("door", .16, "#eceae4")])
h((980.4, 452.8), "white render, bright blue painted heads, bright blue door", wall=R(WHITE), up=[(.5, "sash2")], head="#4d8cc9", garden=(.5, R(WHITE)), sb=0, gf=[("win", .68, "sash2"), ("door", .2, "#4d8cc9", {"surround": "#4d8cc9"})])
h((968.0, 456.9), "buff cladding, small-paned casements, dark door in a black arch, cream wall", wall=B("#c3a883"), up=[(.5, "c2")], stacks=("R",), garden=(.6, R(CREAM)), sb=0, gf=[("win", .68, "c2"), ("door", .2, "#26282b", {"arch": "round", "surround": "#1f2022"})])
h((967.1, 461.1), "cream render, oriel with maroon frames and hipped cap, black shopfront", wall=R(CREAM), up=[(.5, "oriel", 2.0, {"roof": S(), "rise": .55, "wall": R(CREAM), "frame": "#6d2a2e"})], stacks=("R",), shopf=dict(fascia="#1b1c1e", text="KEBAB HOUSE", col="#1f2124"))
h((966.6, 466.4), "cream render, white oriel with pyramid cap, yellow and orange fascia, busy window", wall=R(CREAM), up=_or(), shopf=dict(fascia="#e8b52a", text="LOCKSMITH", ink="#a8401c", col="#d9d6cc"))
def w3_long(F, x0, x1, z1, ev, sb):
    F.box("#3d6b4a", x0, x0 + .35, 0, ev - .1, .07, 0, "FLR")
h((982.8, 479.4), "cream render, green pilaster, three white bow windows, red fascia, black awning, long glazed front", wall=R(CREAM), up=[(t, "bow", 2.3, {"d": .4, "wall": "#eeeeea", "nx": 1, "trim": "#dedbd0"}) for t in (.18, .5, .82)], stacks=("L", "R"), extra=w3_long,
  shopf=dict(fascia="#b32a2a", text="FOOD & WINE", col="#2c3034", awning="#222427", parts=(("w", 3), ("w", 3), ("d", 1.2), ("w", 3), ("w", 2))))
h((983.3, 483.4), "white render, red-brown tile roof, brown-framed sash, door up steps, black railings", wall=R(WHITE), roof=C("#7a4a38"), frame="#5d4030", up=[(.5, "sash2")], stacks=("L",), garden=(.25, B("#8c5743"), "#1b1c1e"), sb=0, gf=[("win", .68, "sash2"), ("door", .2, "#5d4030", {"up": .4})])
h((983.9, 488.2), "white render, small dark casement, black shopfront with down-lights", wall=R(WHITE), roof=C("#7a4a38"), frame="#33363a", up=[(.5, "c2h")], shopf=dict(fascia="#1b1c1e", text="HAIR STUDIO", col="#1f2124"))
def w3_flats(F, x0, x1, z1, ev, sb):
    w = x1 - x0
    # two projecting bays with half-round barrel roofs, an open archway between them
    for a, b in ((x0 + w * .05, x0 + w * .37), (x0 + w * .63, x0 + w * .95)):
        c, r, d = (a + b) / 2, (b - a) / 2, .55
        ops = [T.Op(c + k * r * .6, .95, z, 1.35) for z in (.8, 3.45, 6.1) for k in (-1, 0, 1)]
        F.wall(B("#a3563c"), a, b, -.9, 8.0, ops, y=-d, t=.12)
        for o in ops:
            T.lite(o, F, -d, nz=0, t=.12)
        for x, q in ((a, 1), (b, -1)):
            e = [(x, 0, -.9), (x, -d, -.9), (x, -d, 8.0), (x, 0, 8.0)]
            F.f(B("#a3563c"), e if q > 0 else e[::-1])
        if not T.FAR:
            for z in (2.35, 5.0):
                F.box("#e3dcc6", a + .5, b - .5, z, z + .95, d + .03, -d, "FT")
        n, m = 10, "#8e9498"
        arc = [(c - r * math.cos(math.pi * i / n), 8.0 + r * .62 * math.sin(math.pi * i / n)) for i in range(n + 1)]
        F.f(B("#a3563c"), [(x, -d, z) for x, z in arc[::-1]][::1] if False else [(x, -d, z) for x, z in reversed(arc)])
        for p, q in zip(arc, arc[1:]):
            F.f(m, [(p[0], -d - .15, p[1] + .04), (q[0], -d - .15, q[1] + .04), (q[0], 5.0, q[1] + .04), (p[0], 5.0, p[1] + .04)])
    if not T.FAR:
        for t in (.44, .56):        # two rooflights between the bays
            q = [(x0 + w * t + dx, y, ev + .1 + y * 1.3 / 4.5) for dx, y in ((-.45, 1.3), (.45, 1.3), (.45, 2.5), (-.45, 2.5))]
            F.f((P + "glass", "#000000"), q)
    a, b = x0 + w * .39, x0 + w * .61
    F.box("#1a1c1e", a, b, -.3, 2.75, .02, 0, "F", always=True)
    F.box("#e3dcc6", a - .1, b + .1, 2.75, 3.0, .08, 0, always=True)
h((985.0, 487.9), "1990s flats: orange-red brick, two 3-light bays under half-round grey metal roofs, cream panels, archway between", wall=B("#a3563c"), st=3, eaves=7.6, ridge=8.9, roof=S("#5a5d61"), depth=9, up=[(.5, "c2")], up2=[(.5, "c2")], gf=[], extra=w3_flats)
h((978.3, 506.8), "cream render, oriel with maroon frames and hipped cap, red fascia and shutters", wall=R(CREAM), eaves=5.5, up=[(.5, "oriel", 2.0, {"roof": S(), "rise": .55, "wall": R(CREAM), "frame": "#6d2a2e"})], shopf=dict(fascia="#b32a2a", text="HOT FOOD", col="#a92f2c", parts=(("s", 3), ("d", 1)), shut="#a92f2c"))

GROUP = "w4"       # ---------------------------------- west, s 237 to 286
_dr = lambda col, arch, **k: ("door", .2, col, {"arch": "round", "surround": arch, **k})
_rl = "#1b1c1e"
h((987.9, 510.2), "cream house", wall=R(CREAM), up=[(.28, "sash"), (.74, "sash")], garden=(.6, R(CREAM)), gf=[("win", .68, "sash2"), _dr("#eceae4", "#dedbd0")], stacks=("L",))
for p0, l in (((988.4, 515.2), ()), ((988.8, 519.3), ("L",))):
    h(p0, "one of a grey-white pair, rusticated blocks round the door, black hood", wall=R("#d3d5d4"), up=[(.5, "sash2")], garden=(.6, R("#c9c8c2")), gf=[("win", .68, "sash2"), _dr("#36455c", "#b9bbb8")], stacks=l,
      extra=lambda F, x0, x1, z1, ev, sb: F.box("#1f2022", x0 + .25, x0 + 1.65, 2.72, 2.84, .35, 0))
h((989.2, 523.2), "white house, black-hooded bay, black arched door", wall=R(WHITE), up=[(.28, "sash"), (.72, "sash")], garden=(.6, R(WHITE)), gf=[("cant", .66, 2.2, {"trim": "#1f2022", "top": 2.7}), _dr("#1f2022", "#1f2022")], sb=0, stacks=("R",))
h((989.6, 528.6), "light grey-blue house, white toothed quoins, 4-light bay with black cornice, white arched door", wall=R("#b9c8d6"), quoin=("#eeeeea", "LR"), up=[(.5, "c3")], garden=(.6, R("#c9d2da")), gf=[("cant", .66, 2.1, {"trim": "#1f2022", "top": 2.7, "nx": 1}), _dr("#eceae4", "#eeeeea")], sb=0)
h((990.1, 532.6), "pale cream house, dark brown arched door, pale stone-block wall", wall=R("#ebe4cd"), up=[(.28, "sash"), (.72, "sash")], garden=(.7, Q("#d3ccb8")), gf=[("win", .66, "c3"), _dr("#3f2c22", "#dedbd0")], stacks=("L",))
h((990.6, 537.6), "grey-beige render, arched recess with white door, blue hand rails", wall=R("#c3bcad"), up=[(.28, "sash"), (.72, "sash")], garden=(.5, R("#b5ae9f"), "#4f7fb8"), gf=[("win", .66, "c3"), _dr("#eceae4", "#dedbd0")])
h((991.0, 542.6), "cream-yellow house, arched door and window heads", wall=R("#e6d9ab"), up=[(.5, "sasha")], head="#efe9cf", garden=(.6, R("#dccf9f")), gf=[("win", .67, "sasha"), _dr("#eceae4", "#efe9cf")], stacks=("L",))
h((991.5, 546.6), "white 1-bay house, black shop-front surround, white door", wall=R(WHITE), up=[(.5, "c2")], shopf=dict(fascia="#1f2124", text="BAKERY", col="#1f2124", dcol="#eceae4", parts=(("w", 2), ("d", 1, "#eceae4"))))
h((991.8, 550.4), "corner of Paget Street: grey horizontal boarding upstairs, 3 windows, long white fascia, blue-grey ground floor with 2 wide windows; grey rendered gable", wall=W("#a3a8aa"), side=R("#a3a5a6"), eaves=5.4, ridge=7.8, up=[(.18, "c2"), (.5, "c2"), (.82, "c2")],
  shopf=dict(fascia="#eeeeea", col="#6f8296", parts=(("w", 3), ("d", 1), ("w", 3))))

GROUP = "w5"       # ---------------------------------- west, s 295 to 353
_sage = "#939c84"
def w5_pub(F, x0, x1, z1, ev, sb):
    F.box("#4a3428", x0 + 1.2, x1 - 1.2, 3.02, 3.5, .1, 0)
    F.text("THE WOODLAND TAVERN", (x0 + x1) / 2, 3.26, .115, .28, "#d8c08a", 6)
    c = x0 + (x1 - x0) * .5
    F.box("#1c1d1f", c - .8, c + .8, 2.62, 2.74, .6, 0)
    for x in (c - .7, c + .62):
        F.beam("#1c1d1f", (x, -.03, 2.2), (x, -.5, 2.62), .06)
    G = flank(CUR, (987.3, 569.1), (992.8, 571.4), F)      # Paget Street side: black arched door, black windows
    c = G.W * .5
    G.f("#1c1d1f", [(c - .5, -.04, .1), (c + .5, -.04, .1), (c + .5, -.04, 1.95)] + [(c + .5 * math.cos(math.pi * i / 8), -.04, 1.95 + .5 * math.sin(math.pi * i / 8)) for i in range(1, 9)])
    for t in (.25, .75):
        white_win(G, G.W * t, 3.9, .95, 1.4, "#1f2022")
h((987.3, 569.1), "pub, corner of Paget Street: sage-green painted brick, black plinth, black sashes, two wide arched windows, central door with bracketed hood, parapet", wall=B(_sage), frame="#1f2022", sill="#1f2022", plinth="#1c1d1f", parapet=.6, eaves=5.7, ridge=7.7,
  up=[(.18, "sash2"), (.5, "sash2"), (.86, "oriel", 1.7, {"wall": "#eeeeea", "trim": "#dedbd0"})], stacks=("R",), stack_mat=B("#8c5743"), dormers=(.3,), extra=w5_pub,
  gf=[("win", .22, "sasha", {"w": 2.1, "z": .8, "h": 1.45}), ("door", .5, "#1c1d1f", {"w": 1.1, "glazed": .4}), ("win", .78, "sasha", {"w": 2.1, "z": .8, "h": 1.45})])
h((994.8, 581.7), "cream render 2 storeys, full-width red fascia takeaway; one-storey red brick wing at the pub end", wall=R(CREAM), up=[(.16, "c2"), (.5, "c2"), (.84, "c2")], stacks=("L",),
  shopf=dict(fascia="#b32a2a", text="OFF LICENCE & TAKEAWAY", col="#dcdad2", parts=(("w", 3), ("d", 1), ("w", 3), ("w", 2))),
  extra=lambda F, x0, x1, z1, ev, sb: F.box(B("#8d4f3d"), x1 - 3.0, x1, -.9, 2.9, .5, 0, "FLRT", always=True))
for p0, wc, f, tx in (((997.2, 593.8), WHITE, "#eeeeea", "TAILOR"), ((997.8, 596.8), CREAM, "#6d2a2e", "FLORIST"), ((998.5, 600.3), WHITE, "#80858a", "HOT FOOD"), ((999.1, 603.4), "#e6e0cf", "#eeeeea", "HAIR")):
    h(p0, "white or cream terrace, canted first-floor bay, small shop below", wall=R(wc), up=[(.5, "oriel", 2.0, {"wall": "#eeeeea", "trim": "#dedbd0"})], stacks=("L",) if tx in ("TAILOR", "HOT FOOD") else (), shopf=dict(fascia=f, text=tx, ink="#3b4148" if f == "#eeeeea" else "#efece2", col="#dcdad2"))
def w5_strip(F, x0, x1, z1, ev, sb):
    w = x1 - x0
    for z in (3.2, 5.85):
        F.box("#e6e6e2", x0 + .5, x1 - .5, z, z + .75, .05, 0, "FTB")
_a, _b = halves((1001.2, 609.3), .64)
h((1001.2, 609.3), "2-storey red brick part beside the 3-storey block, white window, the long bronze-brown shop front runs on under it", ring=_b, wall=B("#8d4a38"), eaves=5.6, ridge=7.4, up=[(.5, "c3")], roof=S(),
  shopf=dict(fascia="#4a382a", col="#5d4634", parts=(("w", 2),)))
h((1001.2, 609.3), "1960s-70s block, 3 storeys: red brick, white panel strip of windows, white side wall, bronze-brown long shop front", ring=_a, wall=B("#8d4a38"), side=R(WHITE), st=3, kind="flat", eaves=8.3, parapet=.2, up=[(.2, "c3"), (.5, "c3"), (.8, "c3")], up2=[(.2, "c3"), (.5, "c3"), (.8, "c3")], extra=w5_strip,
  shopf=dict(fascia="#4a382a", text="DINING ROOMS", col="#5d4634", parts=(("w", 2), ("d", 1), ("w", 2))))

GROUP = "w6"       # ---------------------------------- west, s 379 to 445
h((992.1, 652.6), "one-storey dark shop behind the corner, on Stafford Street", toward=_n(.29, -.957), wall=R("#3a3d42"), kind="flat", eaves=3.2, parapet=.2, shopf=dict(top=3.1, fascia="#26282b", text="WORKSHOP", col="#33363a"))
BLUE = "#30456e"
def turn(ring, toward, take, F0, look, end, wall=None):
    """Carry a corner shop's front round onto the side street: `take` metres from one end of that wall."""
    d, a, c = front(ring, toward)
    F = T.Frame(a, c, (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)), F0.y0)
    x0, x1 = (0, min(take, F.W)) if end == "L" else (max(0, F.W - take), F.W)
    T.shop(F, x0, x1, y=-.04, **{**look, "wall": wall or look.get("wall"), "parts": tuple(("g", 1) for _ in range(max(1, int((x1 - x0) / 2.4))))})
def flank(ring, a, b, F0):
    """A frame on a second street wall (a to b), so that it can carry windows."""
    return T.Frame(a, b, (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)), F0.y0)
def white_win(F, x, z, w, h, col="#eeeeea"):
    F.box(col, x - w / 2 - .07, x + w / 2 + .07, z - .07, z + h + .07, .04, 0, "FLRTB")
    F.box("#1a2230", x - w / 2, x + w / 2, z, z + h, .05, 0, "F")
    F.box(col, x - .03, x + .03, z, z + h, .06, 0, "FLR")
def blue_board(F0):
    H = flank(CUR, *front(CUR, _n(.29, -.957))[1:], F0)
    H.box("#e4e4e0", H.W * .5 - 2.5, H.W * .5 + 2.5, 3.45, 5.05, .07, 0, always=True)
    H.box("#3f6fb8", H.W * .5 - 2.42, H.W * .5 + 2.42, 3.53, 4.97, .1, 0, always=True)
SPARES = dict(fascia="#e8c22a", text="CAR SPARES", ink="#30456e", col="#e8c22a", wall=Q("#8f8878"), riser=.7, parts=(("w", 3), ("d", 1), ("w", 3)))
h((1001.9, 656.2), "corner of Stafford Street: deep blue, yellow fascia and window frames, rubble stall riser, slate roof", wall=R(BLUE), eaves=5.3, ridge=7.4, up=[(.3, "c2"), (.72, "c2")], stacks=("L",), shopf=SPARES,
  extra=lambda F, x0, x1, z1, ev, sb: [turn(CUR, _n(.29, -.957), 7, F, SPARES, "L"), blue_board(F)])
h((1009.7, 669.5), "beige narrow house", wall=R("#d2c3a4"), up=[(.5, "c2")], garden=(.6, R("#c4b594")), gf=[("win", .66, "c2"), ("door", .2, "#eceae4")])
h((1010.1, 673.6), "beige painted brick, brown brick panel between the upper windows, small tiled porch", wall=B("#d6c8a8"), up=[(.2, "c2"), (.8, "c2")], gf=[("win", .2, "c2"), ("door", .5, "#eceae4", {"porch": C()}), ("win", .8, "c2")], stacks=("R",),
  extra=lambda F, x0, x1, z1, ev, sb: F.box(B("#75553f"), x0 + (x1 - x0) * .5 - 1.1, x0 + (x1 - x0) * .5 + 1.1, 3.5, 5.0, .03, 0, "FT"))
h((1010.8, 681.9), "white house, brown roof, bay above, dark door", wall=R(WHITE), roof=C("#6b4a3a"), up=[(.5, "oriel", 2.2, {"wall": "#eeeeea"})], gf=[("win", .7, "c3"), ("door", .2, "#26282b")])
h((1011.5, 691.3), "pink-beige render, brown roof, two navy doors", m2=60, wall=R("#d9b9a2"), roof=C("#6b4a3a"), eaves=5.6, up=[(.5, "c3")], gf=[("door", .2, "#23304f"), ("door", .8, "#23304f"), ("win", .5, "c1")])
h((1011.5, 691.3), "tall pale grey villa, roof parapet, wide 4-part upper window, stone bay with columns, arched black door up brick steps", m2=167, wall=R("#c6cacc"), eaves=6.6, parapet=.5, ridge=9.0, up=[(.38, "c4")], string="#dedbd0", stacks=("L",), sb=0,
  gf=[("square", .36, 2.6, {"wall": Q("#d3ccb8"), "cornice": .3, "top": 2.8}), ("door", .83, "#1f2022", {"arch": "round", "up": .7, "surround": "#dedbd0"})])
h((1011.6, 701.0), "grey render, orange-red framed office", wall=R(REND_GREY), roof=C("#6b4a3a"), eaves=5.6, ridge=8.2, up=[(.5, "c2")], shopf=dict(fascia="#c8512a", text="MINICABS", col="#c8512a"))
CONV = dict(fascia="#3f8a52", text="CONVENIENCE", ink="#f4f4f0", col="#b32a2a", parts=(("w", 3), ("d", 1.2), ("w", 3), ("w", 3), ("w", 3)))
h((1000.2, 703.1), "long grey rendered corner building, brown tile roof, white windows, convenience shop with green and white fascia and red frames", wall=R(REND_GREY), roof=C("#6b4a3a"), eaves=5.4, ridge=8.0, depth=9, up=[(.1, "c2"), (.3, "c2"), (.5, "c2"), (.7, "c2"), (.9, "c2")], shopf=CONV,
  extra=lambda F, x0, x1, z1, ev, sb: [F.box("#eeeeea", x0, x1, z1 - .1, z1 + .1, .18, 0, "FTB"), turn(CUR, _n(-.13, .99), 9, F, {**CONV, "text": ""}, "R")])

GROUP = "w7"       # ---------------------------------- west, s 518 to 600
_e = find((1031.8, 798.3))
h((1031.8, 798.3), "pair of 2-storey villas, cream quoins and bays, yellow brick above, flat-roofed cream porch with navy door between them", wall=K("#bfa76b"), quoin=("#e3dabf", "LR"), eaves=6.2, ridge=9.3, kind="hip", up=[(.16, "sash2"), (.5, "sash"), (.84, "sash2")], sb=0,
  gf=[("cant", .2, 2.4, {"wall": R(CREAM), "top": 2.8}), ("cant", .8, 2.4, {"wall": R(CREAM), "top": 2.8}), ("door", .5, "#23304f", {"w": 1.1, "surround": "#e3dabf"})], stacks=(.3, .7), plinth="#e3dabf")
_a, _b = halves((1031.2, 803.4), .5)
_c = lambda F, x0, x1, z1, ev, sb: F.box("#3a3d40", x0, x1, ev - .25, ev - .05, .2, 0, "FTB")
h((1031.2, 803.4), "upper half of a pair: cream, black quoins, black door surround, dark cornice", ring=_a, wall=R(CREAM), quoin=("#2a2b2d", "L"), eaves=5.9, ridge=8.9, sb=0, extra=_c, stacks=("L",), up=[(.3, "sash2"), (.78, "sash")],
  gf=[("cant", .32, 2.0, {"wall": R(CREAM)}), ("door", .8, "#1f2022", {"surround": "#2a2b2d"})])
h((1031.2, 803.4), "lower half: pale grey villa, bay, arched navy door, dark cornice", ring=_b, wall=R("#c3c8cb"), eaves=5.9, ridge=8.9, sb=0, extra=_c, stacks=("R",), up=[(.22, "sash"), (.7, "sash2")],
  gf=[("cant", .68, 2.0, {"wall": R("#cdd1d3")}), ("door", .2, "#26304a", {"arch": "round", "surround": "#dfe1e1"})])
def w7_gables(F, x0, x1, z1, ev, sb):
    # two steep front gables, one window each, over the bays
    w = x1 - x0
    for t in (.25, .75):
        c, r, z0, hh, k = x0 + w * t, w * .235, ev - .15, 3.1, K("#a88e5c")
        F.f(k, [(c - r, -.05, z0), (c + r, -.05, z0), (c, -.05, z0 + hh)])
        F.f(S(), [(c - r - .15, -.25, z0 - .2), (c, -.25, z0 + hh + .08), (c, 4.5, z0 + hh + .08), (c - r - .15, 4.5, z0 - .2)][::-1])
        F.f(S(), [(c + r + .15, -.25, z0 - .2), (c + r + .15, 4.5, z0 - .2), (c, 4.5, z0 + hh + .08), (c, -.25, z0 + hh + .08)][::-1])
        F.beam("#ecebe4", (c - r - .1, -.22, z0 - .1), (c, -.22, z0 + hh), .14, always=True)
        F.beam("#ecebe4", (c + r + .1, -.22, z0 - .1), (c, -.22, z0 + hh), .14, always=True)
        F.rect("#ecebe4", c - .5, c + .5, z0 + .35, z0 + 1.6, -.07)
        F.rect((P + "glass", "#000000"), c - .42, c + .42, z0 + .43, z0 + 1.52, -.09)
h((1037.2, 814.3), "pair of tall brown-yellow stock brick houses, two steep front gables, bays with hipped tops, paired white doors up steps, low brick wall", wall=K("#a88e5c"), eaves=5.9, ridge=8.9, kind="x", sb=0, head="#ecebe4", extra=w7_gables, stacks=("L", "R"),
  up=[(.2, "2sash"), (.42, "slim"), (.58, "slim"), (.8, "2sash")], gf=[("cant", .2, 2.3, {"roof": S(), "rise": .5}), ("door", .43, "#eceae4", {"up": .5}), ("door", .57, "#eceae4", {"up": .5}), ("cant", .8, 2.3, {"roof": S(), "rise": .5})], garden=(3.0, .7, B("#8a6a48")))
def w7_sign(F, x0, x1, z1, ev, sb):
    c = (x0 + x1) / 2
    F.box("#eceae4", c - 2.4, c + 2.4, 2.75, 3.3, .07, 0, "FKLRTB", always=True)
    F.text("MEDICAL CENTRE", c, 3.02, .09, .26, "#26468c", 4.4)
h((989.2, 750.2), "building behind the long wall, not described in the notes: plain brown brick, tiled roof, plain words for a sign (the game put a real surgery's name here)", "unseen", wall=B("#83503f"), roof=C("#6b4a3a"), eaves=4.7, ridge=7.8, sb=0,
  up=[], gf=[("win", .1, "c3"), ("win", .3, "c3"), ("door", .5, "#39424a", {"glazed": .7, "w": 1.6}), ("win", .7, "c3"), ("win", .9, "c3")], extra=w7_sign)
def w7_hall(F, x0, x1, z1, ev, sb):
    # south part: low red brick hall with a stepped gable; north part: 2-storey brown brick
    w = x1 - x0
    F.box(B("#735645"), x0 + w * .45, x1, ev, 6.4, 0, 11.0, "FKLRT", always=True)
    for i in range(7):
        c = x0 + w * .45 + w * .55 * (i + .5) / 7
        F.rect("#e4e2da", c - .85, c + .85, 4.1, 5.5, -.04)
        F.rect((P + "glass", "#000000"), c - .77, c + .77, 4.18, 5.42, -.06)
    c = x0 + w * .22
    for i, r in enumerate((4.2, 3.0, 1.8, .8)):
        F.box(B("#8d4f3d"), c - r, c + r, ev + i * .7, ev + (i + 1) * .7, .05, .3, "FKLRT", always=True)
        F.box("#d8d4c8", c - r - .06, c + r + .06, ev + (i + 1) * .7, ev + (i + 1) * .7 + .08, .1, .35, "FKLRTB")
h((1012.3, 842.0), "modern hall behind the car park: 2-storey brown brick part and a one-storey red brick part with a stepped gable", wall=B("#83503f"), kind="flat", eaves=3.7, parapet=.0, depth=40, gf=[((("win", (i + .5) / 9, "c3", {"z": 1.0, "h": 1.2})) if i != 4 else ("door", .5, "#39424a", {"w": 1.8, "glazed": .7})) for i in range(9)], extra=w7_hall)

WALLS = []


# ---------------------------------------------------------------- things that are not houses
def on(s, side, off, w, ang=0.0):
    """A frame whose wall runs along the street, facing it, `off` metres from its centre line, starting `w`/2 each way."""
    a, b = pt(s - w / 2, off, side), pt(s + w / 2, off, side)
    F = T.Frame(a, b, pt(s, off + 4, side), max(ter(*a), ter(*b), road_y(s)) + .07)
    return F


def fence_run(s0, s1, side, off, ht, col, posts=None, solid=True, step=3.0, cap=None):
    n = max(1, int((s1 - s0) / step))
    for i in range(n):
        a, b = s0 + (s1 - s0) * i / n, s0 + (s1 - s0) * (i + 1) / n
        F = on((a + b) / 2, side, off, b - a)
        F.box(col, 0, F.W, -1.6, ht, .0, .06, "FKLRT", always=True)
        if not T.FAR:
            m = max(1, int(F.W / 1.2))
            for j in range(m):
                F.box(posts or "#24272a", F.W * j / m, F.W * j / m + .08, -.5, ht, .05, 0, "FLRT")
    if solid:
        a, b = pt(s0, off, side), pt(s1, off, side)
        WALLS.append([a, b, min(ter(*a), ter(*b)) - .5, max(road_y(s0), road_y(s1)) + ht])


def bollards(side, ss, off=4.75, col="#1c1d1f"):
    if T.FAR:
        return
    for s in ss:
        F = on(s, side, off, .4)
        F.cyl(col, .2, 0, -.2, .98, .075, .065, 7)
        F.cyl("#d9d6c8", .2, 0, .78, .86, .078, .078, 7, cap=False)
        T.solid_box(F, .125, .275, .075, .075, .98)


def rail(s0, s1, side="E", off=4.65):
    """Steel guard railing along the kerb."""
    if T.FAR:
        return
    n = int((s1 - s0) / 2)
    for i in range(n):
        F = on(s0 + 2 * i + 1, side, off, 2.0)
        for z in (.25, 1.0):
            F.box("#9a9fa3", 0, F.W, z, z + .05, .02, .02, "FKTB")
        for j in range(9):
            x = F.W * j / 8
            F.box("#9a9fa3", x - .012, x + .012, -.2 if j % 8 == 0 else .25, 1.05, .012, .012, "FKLR")
        T.solid_line(F, ((0, 0), (F.W, 0)), 1.05)


def signal(s, side, off):
    """A traffic signal on its pole, one head each way along the street."""
    if T.FAR:
        return
    F = on(s, side, off, .4)
    F.cyl("#33363a", .2, 0, -.2, 3.3, .06, .06, 7)
    F.box("#17181a", .05, .35, 2.25, 3.2, .16, .16, "FKLRTB")
    for z, c in ((2.95, "#7a2a26"), (2.72, "#7a5a26"), (2.49, "#2f8a55")):
        for x, q in ((.04, -1), (.36, 1)):
            e = [(x, .09, z - .09), (x, -.09, z - .09), (x, -.09, z + .09), (x, .09, z + .09)]
            F.f(c, e if q < 0 else e[::-1])


def hoarding(s, side, off, w, cols):
    """A poster board on posts with an invented flat picture."""
    F = on(s, side, off, w)
    F.box("#33363a", 0, F.W, 1.5, 4.6, 0, .2, "FKLRTB", always=True)
    F.rect(cols[0], .12, F.W - .12, 1.62, 4.48, -.02)
    F.f(cols[1], [(.12, -.03, 1.62), (F.W - .12, -.03, 1.62), (F.W - .12, -.03, 2.3), (F.W * .55, -.03, 3.1), (F.W * .3, -.03, 2.5), (.12, -.03, 2.9)][:4] if len(cols) < 3 else [(.12, -.03, 1.62), (F.W - .12, -.03, 1.62), (F.W - .12, -.03, 2.6), (.12, -.03, 2.2)])
    for x in (.6, F.W - .75):
        F.box("#4a4034", x, x + .15, -.6, 1.5, .0, .15, "FKLR", always=True)


def props(g):
    if g == "e1":
        fence_run(57.3, 75.8, "E", 6.5, 2.4, "#3a4656", "#2c3644")
        if not T.FAR:
            F = on(60, "E", 6.5, 3.2)
            for x, c in ((.1, "#d9c26a"), (1.1, "#c9d3d8"), (2.1, "#c77a5a")):
                F.rect(c, x, x + .85, .7, 1.95, -.08)
            F = on(66, "E", 6.3, 1.1)
            F.box("#3d5c46", 0, F.W, -.2, 1.25, .0, .42, "FKLRT")
            T.solid_box(F, 0, F.W, 0, .42, 1.25)
    elif g == "e3":
        bollards("E", [162, 168, 174, 180])
    elif g == "e5":
        fence_run(323.5, 351.5, "E", 7.6, 1.9, "#26282b", "#1d1f21")
        for i, (s, c) in enumerate(((327.5, ("#5f8fae", "#d8c27a", 0)), (334.5, ("#d8a85a", "#7a4f3a", 0)), (341.5, ("#86a878", "#e6e0cc", 0)), (348, ("#b0665a", "#e0d2b0", 0)))):
            hoarding(s, "E", 9.2, 6.0, c)
    elif g == "e6":
        # low wire-basket stone wall along the pavement
        rail(455, 468)
        signal(452, "E", 5.0)
        signal(436, "W", 5.0)
        gw((1033.6, 702.0), (1036.6, 706.6), .7, Q("#9a9484"), "#8a8474", .6)
        gw((1036.6, 706.6), (1055.0, 711.9), .7, Q("#9a9484"), "#8a8474", .6)
    elif g == "e7":
        gw(pt(557.5, 7.2, "E"), pt(565, 7.2, "E"), .6, Q("#a59f8f"), "#b8b2a4", .3)
        F = on(562, "E", 8.0, 2.6)
        F.box("#6f8296", 0, F.W, 1.7, 3.0, 0, .1, "FKLRTB", always=True)
        F.text("FORECOURT PARKING", F.W / 2, 2.35, .03, .2, "#f0f0ec", 2.3)
        for x in (.2, F.W - .3):
            F.box("#5d6267", x, x + .1, -.5, 1.7, -.02, .1, "FKLR", always=True)
        fence_run(518.2, 522.0, "E", 6.6, 1.5, "#e6e5df", "#d5d3cb")
    elif g == "w1":
        bollards("W", [103 + 1.7 * i for i in range(9)], 6.3)
    elif g == "w2":
        bollards("W", [128, 146])
    elif g == "w5":
        bollards("W", [297 + 2.6 * i for i in range(6)], 6.6, "#5a3d2c")
        bollards("W", [325, 331, 340, 346])
        fence_run(354.5, 361.5, "W", 8.6, 1.9, "#1f2124", "#16181a")
        hoarding(358, "W", 9.4, 6.0, ("#7a9ab8", "#e0d8c4", 0))
        fence_run(362.5, 374.5, "W", 9.4, 1.7, "#3b3e42", "#1d1f21")      # car-sales yard on the corner of Stafford Street
        if not T.FAR:
            for i, c in enumerate(("#b8443c", "#e6e4dc", "#3f6fb8")):
                F = on(364.5 + 4 * i, "W", 10.0, 1.2)
                F.cyl("#c9ccce", .1, 0, -.3, 4.2, .035, .03, 6)
                F.box(c, .14, .75, 2.6, 4.1, .01, .01, "FK")
        if True:      # dark maroon bus shelter
            F = on(366.5, "W", 6.9, 3.6)
            m = "#54232b"
            F.box(m, 0, F.W, 2.25, 2.4, .1, 1.35, "FKLRTB", always=True)
            for x in (.02, F.W - .1):
                for y in (0, 1.2):
                    F.box(m, x, x + .08, -.2, 2.25, -y, y + .08, "FKLR", always=True)
            if not T.FAR:
                F.f(P + "clear", [(F.W, 1.24, .3), (0, 1.24, .3), (0, 1.24, 2.2), (F.W, 1.24, 2.2)])
                F.f(P + "clear", [(0, 1.23, .3), (F.W, 1.23, .3), (F.W, 1.23, 2.2), (0, 1.23, 2.2)])
                F.box(m, .4, F.W - .4, .45, .52, -.8, 1.15, "FKLRTB")
            F = on(352.7, "W", 7.4, 1.1)
            F.box("#3d5c46", 0, F.W, -.2, 1.25, .0, .42, "FKLRT")
            T.solid_box(F, 0, F.W, 0, .42, 1.25)
    elif g == "w6":
        bollards("W", [392, 402, 412, 430, 436], 4.75 + 1.9)
    elif g == "w7":
        # long stock-brick wall with red piers, from the footpath corner at Vicarage Road to the villas
        w = [457.6, 462, 472, 482, 492, 502, 512, 517.0]
        off = [9.0, 8.6, 8.6, 8.6, 8.6, 8.6, 8.8, 9.0]
        for i in range(len(w) - 1):
            gw(pt(w[i], off[i], "W"), pt(w[i + 1], off[i + 1], "W"), 2.0, K("#9c8458") if i < 5 else B("#7d5f4b"), "#a08a68", .3, piers=B("#8d4f3d"))
        gw(pt(518.2, 7.4, "W"), pt(522.0, 7.4, "W"), .8, R(WHITE), "#dedbd0", .2)
        gw(pt(525.5, 7.4, "W"), pt(530.0, 7.4, "W"), .8, R(WHITE), "#dedbd0", .2)
        gw(pt(557.5, 8.6, "W"), pt(590.0, 8.6, "W"), 1.8, B("#7d5f4b"), "#a08a68", .25)
        if not T.FAR:
            for i in range(7):      # clipped round trees behind the wall
                F = on(562 + 4.6 * i, "W", 10.4, 1.0)
                F.cyl("#4a3c2e", .5, 0, -.3, 2.0, .09, .07, 6, cap=False)
                ball(F, .5, 0, 2.7, 1.05, "#4a6b35" if i % 2 else "#54763b")
        else:
            for i in range(7):
                F = on(562 + 4.6 * i, "W", 10.4, 1.0)
                F.cyl("#4f7038", .5, 0, 1.8, 3.6, .8, .8, 6, always=True)


def gw(a, b, ht, mat, cap, th=.22, piers=None):
    gwall(a, b, ht, mat, cap, th, piers=piers)


def ball(F, x, y, z, r, col):
    n, m = 9, 6
    p = lambda i, j: (x + r * math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n), y + r * math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n), z + r * .92 * math.cos(math.pi * j / m))
    for i in range(n):
        for j in range(m):
            f = [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i + 1, j)]
            f = f[:3] if j == m - 1 else ([f[0], f[1], f[2]] if j == 0 else f)
            F.f(col, f)


def w984_build():
    """One outline, three houses: a blue-trimmed one at the low end and two with blue office fronts."""
    r = W984
    out = []
    ev = 5.6
    b = find((984.0, 415.3))
    # its two street walls
    es = []
    for i in range(len(r)):
        a, c = r[i], r[(i + 1) % len(r)]
        m = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
        if math.dist(a, c) > 4 and near(m)[0] < 9.5:
            es.append((near(m)[2], a, c))
    return sorted(es)


# ---------------------------------------------------------------- footways the map does not give this street
FOOT = [("E", 17, 105.5), ("E", 117.5, 183.5), ("E", 194.5, 254.5), ("E", 260.5, 363.5), ("W", 46, 122), ("W", 126, 284.5), ("W", 296, 372), ("W", 422, 443.5)]


def footway():
    global FOOT
    rings = [i["ring"] for i in INFO]
    col = (P + "asphalt", "#4b4d50")
    for side, s0, s1 in FOOT:
        n = int((s1 - s0) / 2.0) + 1
        row = []
        for i in range(n + 1):
            s = s0 + (s1 - s0) * i / n
            o = 6.4
            d = 4.4
            while d < 12.5:
                q = pt(s, d, side)
                if any(inside(q, r) for r in rings):
                    o = d + .15
                    break
                d += .1
            else:
                o = (7.55 if 323 < s < 352 else 6.4) if side == "E" else (12 if 101 < s < 122 else 7.5)
            row.append([(pt(s, v, side)) for v in (4.27, 4.42, max(4.6, (o + 4.42) / 2), max(4.7, o))])
        lift = (.1, .19, .33, .3) if side == "W" and 115 < s0 < 240 else (.1, .19, .24, .22)      # the drawn ground bulges here
        y = lambda q, j=0: max(ter(*q) + lift[j], road_y(near(q)[2]) + .1)
        for a, b in zip(row, row[1:]):
            for j in range(3):
                f = [T.wpt(*a[j], y(a[j], j)), T.wpt(*a[j + 1], y(a[j + 1], j + 1)), T.wpt(*b[j + 1], y(b[j + 1], j + 1)), T.wpt(*b[j], y(b[j], j))]
                T.face("#97948a" if j == 0 else (P + "asphalt", "#86483a") if side == "W" and s0 == 296 and near(a[0])[2] < 311 and j == 2 else col, f if side == "W" else f[::-1])
            f = [T.wpt(*a[0], y(a[0]) - .16), T.wpt(*a[0], y(a[0])), T.wpt(*b[0], y(b[0])), T.wpt(*b[0], y(b[0]) - .16)]
            T.face("#97948a", f if side == "W" else f[::-1])


def inside(q, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


def main():
    global CUR, WALLS
    groups = []
    for r in ROWS:
        if r[0] not in groups:
            groups.append(r[0])
    data = {}
    for g in groups:
        rows = [r for r in ROWS if r[0] == g]
        o = None
        for far in (False, True):
            T.FAR = far
            if o is None:
                pts = [q for r in rows for q in (r[6] or find(r[1], r[4])[2])]
                o = (round(sum(p[0] for p in pts) / len(pts)), round(sum(p[1] for p in pts) / len(pts)))
            T.reset(o)
            WALLS.clear()
            infos = []
            for r in rows:
                CUR = r[6] or find(r[1], r[4])[2]
                infos.append(build_row(r))
            if g == "w2":
                t0 = T.tris()
                infos.append(w984_row(t0))
            t0 = T.tris()
            props(g)
            pt_ = T.tris() - t0
            n, surf = T.write(os.path.join(OUT, "lm_sv_canterbury_street_%s%s.glb" % (g, "_far" if far else "")), g)
            print("%s%s: %d buildings, %d triangles, %d surfaces, props %d" % (g, " far" if far else "", len(infos), n, surf, pt_))
            if not far:
                INFO.extend(infos)
                data[g] = {"origin": o, "signs": [list(s) for s in T.SIGNS], "walls": [[*map(lambda v: round(v, 2), (*a, *b)), round(lo, 2), round(hi, 2)] for a, b, lo, hi in WALLS], "fences": [list(w) for w in T.FENCES], "near": n, "far": 0, "props": pt_, "surf": surf}
            else:
                data[g]["far"] = n
                for a, b in zip(INFO[-len(infos):], infos):
                    a["far"] = b["tris"]
    T.FAR = False
    T.reset((1000, 430))
    footway()
    for s0, s1, d0, d1, side in ((560.5, 580.5, 6.3, 12.6, "E"), (411.5, 421.5, 6.3, 9.0, "W")):
        n = int((s1 - s0) / 2)
        for i in range(n):
            for j in range(3):
                e, f = d0 + (d1 - d0) * j / 3, d0 + (d1 - d0) * (j + 1) / 3
                q = [pt(s0 + (s1 - s0) * a / n, b, side) for a, b in ((i, e), (i, f), (i + 1, f), (i + 1, e))]
                q = [T.wpt(*v, ter(*v) + .1) for v in q]
                T.face((P + "asphalt", "#4b4d50"), q if side == "W" else q[::-1])
    n, surf = T.write(os.path.join(OUT, "lm_sv_canterbury_street_foot.glb"), "foot")
    print("footways: %d triangles" % n)
    data["foot"] = {"origin": (1000, 430), "near": n}
    json.dump({"groups": data, "houses": INFO}, open(os.path.join(HERE, "lm_sv_canterbury_street.json"), "w"), indent=0)
    write_gd(data)
    print("%d buildings: %d seen, %d part, %d unseen; largest %s" % (len(INFO), *[sum(i["seen"] == k for i in INFO) for k in ("seen", "part", "unseen")], sorted([(i["tris"], i["look"][:30]) for i in INFO])[-3:]))


def write_gd(data):
    """scripts/lm_sv_canterbury_street.gd = lm_sv_canterbury_street.src.gd plus the tables."""
    j = lambda v: json.dumps(v, ensure_ascii=False)
    out = ["## First points of the mapped outlines these models replace (four points stand for two outlines each).", "const SKIP: Array[Vector2] = ["]
    done = set()
    for i in INFO:
        if i["mapped"] and i["p0"] not in done:
            done.add(i["p0"])
            out.append("\tVector2(%s, %s),    # s %d %s" % (*i["p0"], i["s"], i["side"]))
    out += ["\tVector2(%s, %s),    # part of a neighbour, or cut away" % q for q in EXTRA_SKIP]
    out += ["]", "", "# Written by tools/blender/lm_sv_canterbury_street.py: origin, tile, lettering, outlines and walls for collision.", "const DATA := {"]
    for g, d in data.items():
        o = d["origin"]
        out.append('\t"%s": {"origin": Vector2(%s, %s), "tile": "%d_%d",' % (g, o[0], o[1], o[0] // 1000, o[1] // 1000))
        for k, rows in (("signs", d.get("signs", [])),
                        ("rings", [[round(i["y"] - 1.0, 2), i["top"], *[c for q in i.get("solid", i["ring"]) for c in (round(q[0], 2), round(q[1], 2))]] for i in INFO if i["group"] == g]),
                        ("walls", [[w[4], w[5], *w[:4]] for w in d.get("walls", [])] + d.get("fences", []))):
            if rows:
                out.append('\t\t"%s": [' % k)
                out += ["\t\t\t%s," % j(r) for r in rows]
                out.append("\t\t],")
        out.append("\t},")
    out.append("}")
    src = open(os.path.join(HERE, "lm_sv_canterbury_street.src.gd"), encoding="utf-8").read()
    with open(os.path.join(ROOT, "scripts", "lm_sv_canterbury_street.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write(src + "\n".join(out) + "\n")


def w984_row(t0):
    es = w984_build()
    b = find((984.0, 415.3))
    cen_ring = b[2]
    F0 = None
    ev, rd = 5.5, 7.5
    y = max(ter(*e[1]) for e in es) + .07
    # the outline is cut across at the bend, so each street wall has the ground behind it
    s0, a0, c0 = es[0]
    s1, a1, c1 = es[1]
    joint = [p for p in (a0, c0) if p in (a1, c1)][0]
    e0 = a0 if c0 == joint else c0
    e1 = a1 if c1 == joint else c1
    dep = 9.0
    def back(p, q, other):
        n = (-(q[1] - p[1]), q[0] - p[0])
        L = math.hypot(*n)
        n = (n[0] / L, n[1] / L)
        m = near(p)[1]
        if n[0] * (m[0] - p[0]) + n[1] * (m[1] - p[1]) > 0:
            n = (-n[0], -n[1])
        return n
    n0, n1 = back(e0, joint, 0), back(joint, e1, 0)
    nj = ((n0[0] + n1[0]) / 2, (n0[1] + n1[1]) / 2)
    P_ = lambda p, n: (p[0] + n[0] * dep, p[1] + n[1] * dep)
    y0 = lambda p, q: max(ter(*p), ter(*q)) + .1
    T.house([e0, joint, P_(joint, nj), P_(e0, n0)], (e0, joint), y0(e0, joint), wall=R(CREAM), eaves=ev, ridge=rd, quoin=("#4f7fb8", "LR"), head="#4f7fb8", sb=0, roof=C("#6d6255"), up=[(.5, "c2")], stacks=("L",),
            gf=[("cant", .32, 2.0, {"frame": "#4f7fb8"}), ("door", .82, "#4f7fb8", {"arch": "round", "surround": "#4f7fb8"})])
    mid = ((joint[0] + e1[0]) / 2, (joint[1] + e1[1]) / 2)
    for p, q, np, nq, tx, base in ((joint, mid, nj, n1, "ACCOUNTS", None), (mid, e1, n1, n1, "LETTINGS", B("#7d5f4b"))):
        T.house([p, q, P_(q, nq), P_(p, np)], (p, q), y0(p, q), wall=R(CREAM), eaves=ev, ridge=rd, roof=C("#6d6255"), up=[(.5, "c2")], stacks=("R",) if base else (),
                shopf=dict(fascia="#4f7fb8", text=tx, col="#4f7fb8", wall=base, riser=.7))
    # what lies behind, one storey and a half, on the mapped outline
    F = T.Frame(e0, e1, (sum(p[0] for p in cen_ring) / len(cen_ring), sum(p[1] for p in cen_ring) / len(cen_ring)), y)
    poly = T._clip(T.ring_of(F, cen_ring), dep - .3, False)
    T._walls(F, poly, -.9, 4.4, R("#d8d0ba"), dep - .3, cap=G("#5c5d5e"))
    m = ((e0[0] + e1[0]) / 2, (e0[1] + e1[1]) / 2)
    return {"p0": (984.0, 415.3), "s": round(near(m)[2], 1), "side": "W", "look": "one outline, THREE cream houses: blue quoins, arches and bay on the first, blue shopfronts on the other two", "seen": "seen", "ring": cen_ring,
            "y": round(y, 2), "top": round(y + rd, 2), "tris": T.tris() - t0, "group": "w2", "mid": [round(m[0], 1), round(m[1], 1)], "w": round(math.dist(e0, joint) + math.dist(joint, e1), 1), "mapped": True}


if __name__ == "__main__":
    main()
