# Canterbury Street, Gillingham, s 590 to 1180 of the survey (metres up from the High Street; 590 to 1194 on the map's own
# centre line, which this file uses). One row for every house.
#   python -I lm_sv_canterbury_mid.py      (in tools/blender: writes ../../assets/models/lm_sv_canterbury_mid_*.glb,
#                                           lm_sv_canterbury_mid.json and, from the .src.gd, scripts/lm_sv_canterbury_mid.gd)
# Reads only this project's data (outlines, ground heights). What each house looks like comes from the written survey.
# seen: "seen" = described in the survey, "part" = only partly described or matched by order, "unseen" = plain guess.
# "asm" rows stand where the survey saw a building and the map has none: their outlines are ASSUMED.
import gzip, json, math, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lm_sv_canterbury_mid_types as T
from lm_sv_canterbury_mid_types import R, B, K, S, C, W, Q, G, P
ROOT = os.path.join(HERE, "..", "..")
OUT = os.path.join(ROOT, "assets", "models")
NAME = "lm_sv_canterbury_mid"

# ---------------------------------------------------------------- the project's own map
_H = {}


def survey(x, z):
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


_T = {}


def ter(x, z):
    """The ground as the game draws it, fitted to the roads (lm_sv_canterbury_mid_ground.gd writes it); the survey outside that."""
    if not _T:
        for t in json.load(open(os.path.join(HERE, "lm_sv_canterbury_mid_ground.json"))):
            for i in range(math.floor(min(t[0::3]) / 4), math.floor(max(t[0::3]) / 4) + 1):
                for j in range(math.floor(min(t[1::3]) / 4), math.floor(max(t[1::3]) / 4) + 1):
                    _T.setdefault((i, j), []).append(t)
    best = None
    for ax, az, ay, bx, bz, by, cx, cz, cy in _T.get((math.floor(x / 4), math.floor(z / 4)), ()):
        d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(d) < 1e-6:
            continue
        u, v = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d, ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d
        if u > -1e-4 and v > -1e-4 and u + v < 1.0001:
            h = u * ay + v * by + (1 - u - v) * cy
            best = h if best is None else max(best, h)
    return survey(x, z) if best is None else best


def area(r):
    return sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) / 2


BLD, ROAD, WAYS, _seen = [], [], [], set()
for tile in ("t_0_0", "t_1_0", "t_1_1"):
    for f in json.load(open(os.path.join(ROOT, "data/tiles/%s.json" % tile))):
        p, t = f.get("p"), f.get("t", {})
        if not p:
            continue
        r = [(p[i] / 10, p[i + 1] / 10) for i in range(0, len(p), 2)]
        if "building" in t:
            if 1030 < r[0][0] < 1400 and 800 < r[0][1] < 1420 and (r[0], round(area(r[:-1]))) not in _seen:
                _seen.add((r[0], round(area(r[:-1]))))
                BLD.append((r[0], abs(area(r[:-1])), r[:-1], t))
        elif "highway" in t:
            if t.get("name") == "Canterbury Street" and t["highway"] == "tertiary":
                ROAD.append(r)
            if any(1030 < q[0] < 1420 and 820 < q[1] < 1420 for q in r):
                WAYS.append((t, r))
CL = [(1030.0, 277.7)]
go = True
while go:
    go = False
    for r in ROAD:
        if math.dist(r[-1], CL[-1]) < 0.06 or math.dist(r[0], CL[-1]) < 0.06:
            CL += (r if math.dist(r[0], CL[-1]) < 0.06 else r[::-1])[1:]
            ROAD.remove(r)
            go = True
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
    return (round(p[0] + n[0] * off, 2), round(p[1] + n[1] * off, 2))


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


def back_to(q, off=5.8):
    """A front that the map puts nearer than this to the middle of the street (8.5 m of carriageway in the game) moves back,
    so that a footway of about 1.5 m is left."""
    d, c, s = near(q)
    return q if d >= off or not 585 < s < 1156 else (round(c[0] + (q[0] - c[0]) * off / d, 2), round(c[1] + (q[1] - c[1]) * off / d, 2))


MOVED = [(b[0], round(max(math.dist(q, back_to(q)) for q in b[2]), 2)) for b in BLD if any(q != back_to(q) for q in b[2])]
BLD = [(b[0], b[1], [back_to(q) for q in b[2]], b[3]) for b in BLD]


def find(p0, m2=None):
    c = [b for b in BLD if math.dist(b[0], p0) < 0.06 and (m2 is None or abs(b[1] - m2) < 3)]
    assert len(c) == 1, (p0, m2, [(b[0], b[1]) for b in c])
    return c[0]


def front(r, toward=None):
    """The street wall of an outline: the nearest edge that looks at the road, or the foremost one looking `toward`."""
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
            f, d = n[0] * toward[0] + n[1] * toward[1], -(m[0] * toward[0] + m[1] * toward[1])
        else:
            d, c, _ = near(m)
            f = (n[0] * (c[0] - m[0]) + n[1] * (c[1] - m[1])) / d
        if f > 0.75 and (best is None or d < best[0]):
            best = (d, a, b)
    return best


def inside(q, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


unit = lambda dx, dz: (dx / math.hypot(dx, dz), dz / math.hypot(dx, dz))
mix = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

# ---------------------------------------------------------------- rows
ROWS, INFO, WALLS = [], [], []
WHITE, CREAM, TAN, GREY, BGREY = "#eeeeea", "#e8dfc6", "#c9ab84", "#b4b5b3", "#93a3b3"
RED, STOCK, BROWN = "#a4553c", "#a78f5e", "#7d5a47"
DW, DK = "#eceae4", "#1d1f22"


def h(p0, look, seen="seen", m2=None, toward=None, ring=None, y=None, lift=0.0, src=None, **k):
    """src: the mapped outline a cut-up row belongs to."""
    ROWS.append((GROUP, p0, look, seen, m2, toward, ring, y, lift, src, k))


def asm(s0, s1, sd, off, depth, look, seen="seen", off1=None, **k):
    """A house the survey saw where the map has none: the outline is assumed, square to the road."""
    r = [pt(s0, off, sd), pt(s1, off1 or off, sd)]
    n = unit(r[1][1] - r[0][1], -(r[1][0] - r[0][0]))
    if sd == "W":
        n = (-n[0], -n[1])
    r += [(round(r[1][0] + n[0] * depth, 2), round(r[1][1] + n[1] * depth, 2)), (round(r[0][0] + n[0] * depth, 2), round(r[0][1] + n[1] * depth, 2))]
    h(r[0], look + ". OUTLINE ASSUMED: not in the map", seen, ring=r, **k)


def asw(a, b, depth, inn, look, seen="seen", **k):
    """The same between two world points; `inn` is any point behind the front."""
    n = unit(b[1] - a[1], -(b[0] - a[0]))
    if n[0] * (inn[0] - a[0]) + n[1] * (inn[1] - a[1]) < 0:
        n = (-n[0], -n[1])
    r = [a, b] + [(round(q[0] + n[0] * depth, 2), round(q[1] + n[1] * depth, 2)) for q in (b, a)]
    h(a, look + ". OUTLINE ASSUMED: not in the map", seen, ring=r, wallline=(a, b), **k)


def cut(p0, t0, t1, m2=None):
    """A slice of a four-cornered merged outline, between two fractions of its street wall in rising s."""
    r = find(p0, m2)[2]
    _, a, b = front(r)
    if near(a)[2] > near(b)[2]:
        a, b = b, a
    o = [q for q in r if q not in (a, b)]
    c = min(o, key=lambda q: math.dist(q, b))
    d = min([q for q in o if q != c], key=lambda q: math.dist(q, a))
    R2 = lambda q: (round(q[0], 2), round(q[1], 2))
    return [R2(mix(a, b, t0)), R2(mix(a, b, t1)), R2(mix(d, c, t1)), R2(mix(d, c, t0))]


def stairs(F, ring, k, lift):
    """Outside steps from a raised ground floor down to the front path, with solid sloping sides."""
    if T.FAR:
        return
    sb = k.get("sb", 0.0)
    x0, x1 = T._span(T.ring_of(F, ring), sb + 0.02)
    for it in k.get("gf", ()):
        if it[0] != "door":
            continue
        o = it[3] if len(it) > 3 else {}
        ww = o.get("w", 0.95)
        cx = min(max(x0 + (x1 - x0) * it[1], x0 + ww / 2 + 0.15), x1 - ww / 2 - 0.15)
        n = max(2, int(round((lift + 0.12) / 0.19)))
        a, b = cx - ww / 2 - 0.06, cx + ww / 2 + 0.06
        for i in range(n):
            F.box("#a9a498", a, b, -lift - 0.5, 0.1 - (lift + 0.1) * i / n, 0.3 + 0.27 * i - sb, sb + (0.0 if i == 0 else -0.3 - 0.27 * (i - 1)), "FT")
        c, e = k.get("cheek", R("#dedbd0")), 0.3 + 0.27 * n
        for x in (a - 0.14, b):
            p = [(x, sb, -lift - 0.5), (x, sb - e, -lift - 0.5), (x, sb - e, -lift + 0.42), (x, sb, 0.62)]
            F.f(c, p)
            F.f(c, [(q[0] + 0.14, q[1], q[2]) for q in p[::-1]])
            F.f(c, [(x, sb - e, -lift + 0.42), (x + 0.14, sb - e, -lift + 0.42), (x + 0.14, sb, 0.62), (x, sb, 0.62)])
            F.f(c, [(x, sb - e, -lift - 0.5), (x + 0.14, sb - e, -lift - 0.5), (x + 0.14, sb - e, -lift + 0.42), (x, sb - e, -lift + 0.42)])


def build_row(row):
    g, p0, look, seen, m2, toward, ring, y, lift, src, k = row
    k = dict(k)
    t = {}
    if ring is None:
        b = find(p0, m2)
        ring, t = b[2], b[3]
    elif src:
        t = find(src)[3]
    if "wallline" in k:
        a, c = k.pop("wallline")
    else:
        a, c = front(ring, toward)[1:]
    mid = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
    if "splay" in k:            # (corner, metres off the street front, metres off the side)
        C0, l1, l2 = k.pop("splay")
        i = min(range(len(ring)), key=lambda j: math.dist(ring[j], C0))
        C0, o = ring[i], (a if math.dist(c, ring[i]) < .1 else c)
        nb = [ring[i - 1], ring[(i + 1) % len(ring)]]
        fr, sd = sorted(nb, key=lambda e: math.dist(e, o))
        p1, p2 = [tuple(round(v, 2) for v in mix(C0, e, l / math.dist(C0, e))) for e, l in ((fr, l1), (sd, l2))]
        k["roofring"], k["chop"] = ring, (C0, p1, p2)
        ring = ring[:i] + ([p1, p2] if nb[0] == fr else [p2, p1]) + ring[i + 1:]
        a, c = o, p1
    q = near(mid)
    gap = q[0] - 6.3 if not toward else 1.0      # free ground between the footway and the wall
    hr, hw, gg = float(t.get("_hr", 78)) / 10, float(t.get("_hw", 55)) / 10, float(t.get("_g", 0)) / 10
    if y is None:
        n = ((q[1][0] - mid[0]) / q[0], (q[1][1] - mid[1]) / q[0]) if not toward else toward
        y = max(ter(e[0] + n[0] * 0.4, e[1] + n[1] * 0.4) for e in (a, c)) + 0.15
    feet = [ter(*e) for e in ring] + [ter(*mix(e, v, .5)) for e, v in zip(ring, ring[1:] + ring[:1])]
    y += lift
    T.BASE = min(-0.9, min(feet) - y - 0.25)
    cheek = k.pop("cheek", None)
    if "eaves" not in k:
        k["eaves"] = min(6.0, max(5.3, hw - lift))
    if "ridge" not in k:
        k["ridge"] = (gg + hr - y) if gg else hr
        if k.get("st", 2) == 2:
            k["ridge"] = min(k["ridge"], k["eaves"] + 4.2)
    if k.get("kind", "x") in "x" and k["ridge"] - k["eaves"] < 1.7 and not k.get("parapet") and k.get("st", 2) == 2:
        k["ridge"] = k["eaves"] + 1.7
    if k.get("kind") == "hip" and k["ridge"] - k["eaves"] < 1.6:
        k["ridge"] = k["eaves"] + 1.6
    if ("gf" in k and any(i[0] in ("cant", "square") for i in k["gf"]) or k.get("garden")) and "sb" not in k:
        k["sb"] = 0.0 if gap > 0.7 else 0.6
    if k.get("garden") and not isinstance(k["garden"][1], float):
        k["garden"] = (-0.02 if k.get("sb") else min(max(gap, 0.6), 2.9), *k["garden"])
    if k.get("garden") and lift:
        k["garden"] = (k["garden"][0], k["garden"][1] - lift, *k["garden"][2:])
    t0 = T.tris()
    F = T.house(ring, (a, c), y, **k)
    if lift > 0.3:
        stairs(F, ring, dict(k, **({"cheek": cheek} if cheek else {})), lift)
    top = y + (k["ridge"] if k.get("kind") != "flat" else k["eaves"] + k.get("parapet", 0.0))
    return {"p0": src or p0, "s": round(q[2], 1), "side": "E" if (mid[0] - q[1][0]) * at(q[2])[1][1] - (mid[1] - q[1][1]) * at(q[2])[1][0] > 0 else "W",
            "look": look, "seen": seen, "ring": ring, "y": round(y, 2), "base": round(y + T.BASE, 2), "lift": lift, "top": round(top, 2), "tris": T.tris() - t0, "group": g,
            "mid": [round(mid[0], 1), round(mid[1], 1)], "w": round(math.dist(a, c), 1), "mapped": bool(t)}


# ---------------------------------------------------------------- extra parts
def seq(*fs):
    def f(*a):
        for g in fs:
            g(*a)
    return f


def gab(t, r, hh, wall=None, roof=None, barge="#ecebe4", win=None, frame=False, back=3.6, lo=0.0, tooth=None, band=None):
    """A steep front gable over a bay: t place, r half width, hh height. win: (width, height, arched). frame: timber pattern."""
    def f(F, x0, x1, z1, ev, sb):
        c, z0, w, rf = x0 + (x1 - x0) * t, ev - 0.12 - lo, wall or R(WHITE), roof or S()
        rr = min(r, c - x0 + 0.02, x1 - c + 0.02)
        y = sb - 0.05
        F.f(w, [(c - rr, y, z0), (c + rr, y, z0), (c, y, z0 + hh)])
        k = hh / rr
        for q in (-1, 1):
            e = [(c + q * (rr + 0.14), y - 0.22, z0 - 0.14 * k), (c, y - 0.22, z0 + hh + 0.05), (c, sb + back, z0 + hh + 0.05), (c + q * (rr + 0.14), sb + back, z0 - 0.14 * k)]
            F.f(rf, e if q > 0 else e[::-1])
            F.f("#4a443c", (e if q < 0 else e[::-1]))
            F.beam(barge, (c + q * (rr + 0.1), y - 0.2, z0 - 0.08 * k), (c, y - 0.2, z0 + hh), 0.17, 0.05, always=True)
        if T.FAR:
            return
        if frame:
            for z in (0.12, hh * 0.42):
                a = rr * (1 - z / hh)
                F.box(frame, c - a, c + a, z0 + z, z0 + z + 0.1, 0.03 - y, y, "FTB")
            for x in (-0.55, -0.2, 0.2, 0.55):
                top = hh * (1 - abs(x)) - 0.12
                F.box(frame, c + x * rr - 0.045, c + x * rr + 0.045, z0 + 0.1, z0 + top, 0.028 - y, y, "FLR")
        if band:
            for z in band:
                a = rr * (1 - z / hh)
                F.box("#e6e2d6", c - a, c + a, z0 + z, z0 + z + 0.14, 0.04 - y, y, "FTB")
        if win:
            o = T.Op(c, win[0], z0 + hh * 0.2, win[1], "round" if len(win) > 2 and win[2] else "")
            F.f("#ecebe4", [(o.x0 - .08, y - .02, o.z0 - .08), (o.x1 + .08, y - .02, o.z0 - .08), (o.x1 + .08, y - .02, o.z1)] + [(a, y - .02, b) for a, b in o.curve(.08)] + [(o.x0 - .08, y - .02, o.z1 + (0 if o.arch else .08))])
            F.pane((P + "glass", "#000000"), o, y - .035)
    return f


def hood(x0t, x1t, z=2.72, rise=0.5, out=0.85, mat=None, fas="#e6e3da"):
    """A tiled lean-to over the ground floor bay and door."""
    def f(F, x0, x1, z1, ev, sb):
        a, b, m = x0 + (x1 - x0) * x0t, x0 + (x1 - x0) * x1t, mat or C("#6b4a3a")
        y0, y1 = sb - out, sb
        F.f(m, [(a, y0, z), (b, y0, z), (b, y1, z + rise), (a, y1, z + rise)])
        F.f(fas, [(a, y0, z - .14), (b, y0, z - .14), (b, y0, z), (a, y0, z)])
        F.f(fas, [(a, y1, z - .14), (b, y1, z - .14), (b, y0, z - .14), (a, y0, z - .14)][::-1])
        F.f(fas, [(a, y1, z - .14), (a, y0, z - .14), (a, y0, z), (a, y1, z + rise)])
        F.f(fas, [(b, y0, z - .14), (b, y1, z - .14), (b, y1, z + rise), (b, y0, z)])
    return f


def plates(a, b, wins, y0=None, frame="#ecebe4", off=0.0, out=0.03):
    """Flat windows on any other wall a-b: [(place 0..1, sill, width, height)], heights above the ground or y0."""
    def f(F, x0, x1, z1, ev, sb):
        ring = CUR
        c = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
        E = T.Frame(a, b, c, y0 if y0 is not None else F.y0)
        for w in wins:
            t, z, ww, hh = w[:4]
            x = E.W * t
            if len(w) > 4 and w[4]:
                E.box(w[4], x - ww / 2, x + ww / 2, z, z + hh, out + off, 0, "FLRT", always=True)
                continue
            E.rect(frame, x - ww / 2 - .07, x + ww / 2 + .07, z - .07, z + hh + .07, -out - off)
            E.rect((P + "glass", "#ffb060" if (int(x * 7) % 3 == 0) else "#000000"), x - ww / 2, x + ww / 2, z, z + hh, -out - off - .015)
            if not T.FAR and ww > .9:
                E.rect(frame, x - .025, x + .025, z, z + hh, -out - off - .025)
    return f


def faces(*fs):
    """Shop fronts and upper windows on the other faces of a corner building: (a, b, shop options, [upper windows as in plates])."""
    def f(F, x0, x1, z1, ev, sb):
        c = (sum(p[0] for p in CUR) / len(CUR), sum(p[1] for p in CUR) / len(CUR))
        for a, b, sh, ups in fs:
            E = T.Frame(a, b, c, F.y0)
            if sh:
                T.shop(E, 0, E.W, **sh)
            plates(a, b, ups, F.y0)(F, x0, x1, z1, ev, sb)
            E.box("#f2f2ee", -.05, E.W + .05, ev - .2, ev + .02, .16, -.02, "FLRTB", always=True)
    return f


def corner(p0, C0, l1, l2, m2=None):
    """The two points of a splayed corner, as build_row makes them: on the front and on the side."""
    r = find(p0, m2)[2]
    i = min(range(len(r)), key=lambda j: math.dist(r[j], C0))
    a, c = front(r)[1:]
    o = a if math.dist(c, r[i]) < .1 else c
    fr, sd = sorted([r[i - 1], r[(i + 1) % len(r)]], key=lambda e: math.dist(e, o))
    return [tuple(round(v, 2) for v in mix(r[i], e, l / math.dist(r[i], e))) for e, l in ((fr, l1), (sd, l2))]


def skylights(ts, u0, u1, w, glass="#ffb060", frame="#33302d", rows=1):
    """Panes lying on the front slope of a ridge roof: places along the front, from u0 to u1 of the way up."""
    def f(F, x0, x1, z1, ev, sb):
        half = (F.D - sb) / 2
        p = lambda x, u, up: (x, sb + half * u - up * F.rise / math.hypot(half, F.rise), ev + F.rise * u + up * half / math.hypot(half, F.rise))
        for t in ts:
            c = x0 + (x1 - x0) * t
            for m, g, up in ((frame, 0, .1), ((P + "glass", glass), .07, .115)):
                e = g / math.hypot(half, F.rise)
                a, b, v0, v1 = c - w / 2 + g, c + w / 2 - g, u0 + e, u1 - e
                F.f(m, [p(a, v0, up), p(b, v0, up), p(b, v1, up), p(a, v1, up)])
                if g == 0:
                    F.f(m, [p(a, v0, -.05), p(b, v0, -.05), p(b, v0, up), p(a, v0, up)])
                    F.f(m, [p(a, v1, -.05), p(a, v0, -.05), p(a, v0, up), p(a, v1, up)])
                    F.f(m, [p(b, v0, -.05), p(b, v1, -.05), p(b, v1, up), p(b, v0, up)])
    return f


def edge(ring, q):
    """The edge of an outline whose middle is nearest to q."""
    return min(((ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring)) if math.dist(ring[i], ring[(i + 1) % len(ring)]) > 1.5),
               key=lambda e: math.dist(mix(e[0], e[1], .5), q))


def low_body(ring, mat, z0, z1, cap=None):
    T.body(mat, ring, z0, z1, cap=None)
    F = T.Frame(ring[0], ring[1], (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)), z1)
    poly = T.ring_of(F, ring)
    n = len(poly)
    if sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n)) < 0:
        poly = poly[::-1]
    for t in T._ears(poly):
        F.f(cap or G("#5c5d5e"), [(p[0], p[1], 0) for p in t])


def gwall(a, b, ht, mat, cap="#b8b2a4", th=.22, step=4.0, piers=None, solid=True, rail=None):
    """A free-standing wall between two game points, stepping with the ground; rail: height of railings on top."""
    L = math.dist(a, b)
    n = max(1, int(L / step + .5))
    u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    for i in range(n):
        p, q = (a[0] + u[0] * L * i / n, a[1] + u[1] * L * i / n), (a[0] + u[0] * L * (i + 1) / n, a[1] + u[1] * L * (i + 1) / n)
        y0 = (ter(*p) + ter(*q)) / 2
        F = T.Frame(p, q, (p[0] - u[1] * 5, p[1] + u[0] * 5), y0)
        F.box(mat, 0, F.W, -.8, ht, 0, th, "FKLR", always=True)
        F.box(cap, -.03, F.W + .03, ht, ht + .08, .04, th + .04, "FKLRTB", always=True)
        if piers:
            F.box(piers, -.02, .45, -.8, ht + .2, .09, th + .09, "FKLRT", always=True)
        if rail:
            F.box("#1b1c1e", 0, F.W, ht + rail - .06, ht + rail, 0, .05, "FKTB", always=True)
            if T.FAR:
                F.rect((P + "clear"), 0, F.W, ht, ht + rail)
            else:
                m = max(1, int(F.W / .16))
                for j in range(m):
                    F.rect("#1b1c1e", F.W * j / m, F.W * j / m + .035, ht, ht + rail + .06, .02)
                    F.f("#1b1c1e", [(F.W * j / m + .035, .025, ht), (F.W * j / m, .025, ht), (F.W * j / m, .025, ht + rail + .06), (F.W * j / m + .035, .025, ht + rail + .06)])
    if solid:
        WALLS.append([a, b, min(ter(*a), ter(*b)) - .5, max(ter(*a), ter(*b)) + ht + (rail or 0)])


def on(s, side, off, w):
    """A frame whose wall runs along the street, facing it, `off` metres from its centre line, `w` wide about s."""
    a, b = pt(s - w / 2, off, side), pt(s + w / 2, off, side)
    return T.Frame(a, b, pt(s, off + 4, side), max(ter(*a), ter(*b)) + .13)


def bollards(side, ss, off=4.75, col="#1c1d1f", band="#d9d6c8"):
    if T.FAR:
        return
    for s in ss:
        F = on(s, side, off, .4)
        F.cyl(col, .2, 0, -.2, .98, .075, .065, 7)
        F.cyl(band, .2, 0, .78, .86, .078, .078, 7, cap=False)
        T.solid_box(F, .125, .275, .075, .075, .98)


def ball(F, x, y, z, r, col, n=8, m=5, sq=.92):
    p = lambda i, j: (x + r * math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n), y + r * math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n), z + r * sq * math.cos(math.pi * j / m))
    for i in range(n):
        for j in range(m):
            f = [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i + 1, j)]
            F.f(col, f[:3] if j == m - 1 else ([f[0], f[1], f[2]] if j == 0 else f))


def shrub(s, side, off, r, col="#4a6b35"):
    F = on(s, side, off, 1.0)
    ball(F, .5, 0, r * .8, r, col, 7, 4)


def shelter(s, side, off, col, w=3.6):
    F = on(s, side, off, w)
    F.box(col, 0, F.W, 2.25, 2.4, .1, 1.35, "FKLRTB", always=True)
    for x in (.02, F.W - .1):
        for y in (0, 1.2):
            F.box(col, x, x + .08, -.2, 2.25, -y, y + .08, "FKLR", always=True)
    if not T.FAR:
        for y, r in ((1.24, 0), (1.23, 1)):
            f = [(0, y, .3), (F.W, y, .3), (F.W, y, 2.2), (0, y, 2.2)]
            F.f(P + "clear", f if r else f[::-1])
        F.box(col, .4, F.W - .4, .45, .52, -.8, 1.15, "FKLRTB")


# ================================================================ EAST SIDE, going up
GROUP = "e1"       # ---------------------------------- s 590 to 655
asm(590.2, 597.8, "E", 6.7, 7.4, "cream render, 2 storeys, shallow eaves, two white doors on the pavement", wall=R(CREAM), eaves=5.2, ridge=7.1, stacks=("R",),
    up=[(.17, "c2"), (.5, "c2"), (.83, "c2")], gf=[("win", .15, "c2"), ("door", .39, DW), ("door", .61, DW), ("win", .85, "c2")])
asm(598.4, 605.6, "E", 6.7, 9.0, "tall white rendered 3-storey front, small white windows", wall=R(WHITE), st=3, eaves=8.2, ridge=9.9, stacks=("L",),
    up=[(.25, "c1"), (.75, "c1")], up2=[(.25, "c1"), (.75, "c1")], gf=[("win", .28, "c2h"), ("door", .75, "#5a5f66")])
asm(620.0, 626.6, "E", 6.9, 8.0, "house that stood under scaffold: plain rendered 2-storey guess", "unseen", wall=R("#dcd6c8"), eaves=5.5, ridge=7.7, stacks=("R",), up=[(.27, "sash"), (.73, "sash")], gf=[("win", .3, "c2"), ("door", .78, "#5a5f66")])
_NILE = unit(4.3, 1.3)
_a, _b = find((1101.1, 875.9))[2], find((1104.1, 876.8))[2]
_s = unit(-1.1, 4.0)
h((1101.1, 875.9), "one of two brown brick houses end-on behind the corner shop, brick gable with white windows", "seen", toward=unit(-(-1.1), 4.4), wall=B(BROWN), eaves=5.5, stacks=("R",), up=[(.5, "c2")],
  gf=[("win", .3, "c2"), ("door", .78, "#3b4a5c")])
h((1104.1, 876.8), "the second brown brick house", "part", toward=unit(1.1, 4.4), wall=B(BROWN), eaves=5.5, stacks=("R",), up=[(.5, "c2")], gf=[("win", .3, "c2"), ("door", .78, DW)])
asm(646.2, 651.8, "E", 5.9, 5.2, "one-storey double shop on the corner of Nile Road: bright blue shutters and fascia, low flat roof", wall=R("#dcdad2"), kind="flat", eaves=3.2, parapet=.15,
    shopf=dict(top=3.1, fascia="#1f5fb8", text="HARDWARE", ink="#f2f2ee", col="#2c6cc4", parts=(("s", 2), ("s", 2)), shut="#2f74cc", fh=.6))

GROUP = "e2"       # ---------------------------------- s 656 to 745, Nile Road to Gillingham Road
asm(668.2, 675.4, "E", 7.0, 8.0, "cream rendered 2-storey side wall with one window", wall=R(CREAM), eaves=5.6, ridge=7.8, up=[(.5, "c2")], gf=[], stacks=("R",))
asm(687.0, 694.5, "E", 8.6, 9.0, "big grey rendered blank gable", wall=R("#a3a5a6"), kind="y", eaves=5.8, ridge=8.9, up=[], gf=[], roof=S("#55585d"))
_P = find((1143.9, 955.4))[2]
E2LOW = [_P[0], _P[1], _P[2], _P[3], _P[8]]
E2HI = [_P[3], _P[4], _P[5], _P[6], _P[7], _P[8]]
def e2_low(F, x0, x1, z1, ev, sb):
    # moulded cornice and stone balls round the low slate-blue front, tall blank white panel
    c = (1150, 962)
    for a, b in ((_P[0], _P[1]), (_P[1], _P[2]), (_P[2], _P[3])):
        E = T.Frame(a, b, c, F.y0)
        E.box("#dcd8cc", -.05, E.W + .05, 3.0, 3.22, .2, 0, always=True)
        E.box("#dcd8cc", -.05, E.W + .05, 3.5, 3.72, .16, .2, "FKLRTB", always=True)
        if not T.FAR:
            for x in (.2, E.W - .2):
                E.cyl("#dcd8cc", x, .05, 3.7, 3.95, .1, .1, 6)
                ball(E, x, .05, 4.12, .22, "#dcd8cc", 7, 5)
    E = T.Frame(_P[1], _P[2], c, F.y0)
    E.box("#eeeeea", 1.0, E.W - 1.0, .7, 4.7, .1, .15, "FKLRT", always=True)
    # the upper building's end towards the junction and its Gillingham Road side
    E = T.Frame(_P[4], _P[5], c, F.y0)
    E.box("#46566a", 0, E.W, -.9, 3.0, .03, 0, "FT", always=True)
    E.box("#dcd8cc", 0, E.W, 3.0, 3.2, .15, 0, always=True)
    plates(_P[4], _P[5], [(t, z, 1.1, 1.4) for t in (.12, .37, .63, .88) for z in (1.0, 3.9)], F.y0, off=.03)(F, x0, x1, z1, ev, sb)
h((1143.9, 955.4), "corner of Gillingham Road: 2 storeys, white upper floor over a dark blue-grey ground floor", ring=E2HI, src=(1143.9, 955.4), wallline=(_P[3], _P[4]), wall=R(WHITE), gwall=("%spaint" % P, "#46566a"), eaves=6.0, ridge=9.0, depth=9.0,
  kind="hip", stacks=(.5,), string="#dcd8cc", up=[(.25, "sash2"), (.75, "sash2")], gf=[("win", .22, "sash2"), ("door", .5, "#2b3644", {"w": 1.2, "surround": "#dcd8cc"}), ("win", .78, "sash2")], extra=e2_low)
h((1143.9, 955.4), "one-storey dark slate-blue front with moulded cornice, stone ball finials and a tall blank white panel", ring=E2LOW, src=(1143.9, 955.4), wallline=(_P[1], _P[2]), wall=("%spaint" % P, "#46566a"), kind="flat", eaves=3.5, gf=[])

GROUP = "e3"       # ---------------------------------- s 750 to 828
def e3_flats(F, x0, x1, z1, ev, sb):
    w = x1 - x0
    c = x0 + w * .3
    F.box("#ddd3b8", c - 1.5, c + 1.5, .2, ev - .25, .06, 0, "FLRT", always=True)
    for z in (.45, 3.1, 5.75):
        for d in (-.7, .7):
            F.rect("#ecebe4", c + d - .6, c + d + .6, z, z + 2.0, -.08)
            F.rect((P + "glass", "#ffb060" if z > 3 and d > 0 else "#000000"), c + d - .52, c + d + .52, z + .08, z + 1.92, -.095)
_fl = [tuple(round(v, 2) for v in mix((1170.3, 981.3), e, 2.4 / math.dist((1170.3, 981.3), e))) for e in ((1195.3, 998.7), (1174.9, 974.6))]
h((1174.9, 974.6), "3-storey modern flats: buff-yellow brick, dark hipped slate roof, small white windows, cream panel with paired French windows, splayed corner, black railings at the pavement", toward=unit(-1.75, 2.55), splay=((1170.3, 981.3), 2.4, 2.4), wall=K("#c9b06f"), st=3, eaves=8.2, ridge=10.8, kind="hip", roof=S("#3e4146"),
  up=[(t, "c1") for t in (.06, .15, .45, .56, .67, .78, .9)], up2=[(t, "c1") for t in (.06, .15, .45, .56, .67, .78, .9)], gf=[("win", t, "c1") for t in (.06, .15, .45, .56, .67, .9)] + [("door", .79, "#3a4048", {"w": 1.3, "glazed": .7})], extra=seq(e3_flats, faces((*_fl, None, [(.5, z, .85, 1.1) for z in (1.0, 3.75, 6.35)]), (_fl[1], (1174.9, 974.6), None, [(t, z, .85, 1.1) for t in (.3, .75) for z in (1.0, 3.75, 6.35)]))))
asw((1161.25, 1002.3), (1163.1, 1006.4), 8.5, (1175, 998), "small white 2-storey shop, black fascia, red trim", wall=R(WHITE), up=[(.5, "c2")], stacks=("L",), shopf=dict(fascia="#1b1c1e", text="BARBER", col="#b0322d"))
asw((1163.1, 1006.4), (1164.8, 1010.0), 8.5, (1175, 998), "narrow cream one", wall=R(CREAM), up=[(.5, "sash")], eaves=5.6, ridge=7.6, shopf=dict(fascia="#8a7a5c", text="KEYS CUT", col="#e4e0d4"))
asw((1164.95, 1010.4), (1168.4, 1018.0), 9.5, (1180, 1005), "tan rendered building set forward, with a dark blue-grey rendered gable end", wall=R(TAN), side=R("#4a5868"), eaves=5.7, ridge=8.4, up=[(.27, "c2"), (.73, "c2")], stacks=("R",),
    shopf=dict(fascia="#5c4a3c", text="SECOND HAND", col="#d8cdb8", parts=(("w", 2), ("d", 1), ("w", 2))))
asw((1169.1, 1019.5), (1173.4, 1028.95), 9.0, (1182, 1012), "chemist: white render, one 3-light upper window, white fascia, bright blue front", wall=R(WHITE), up=[(.5, "c3")], stacks=("L",),
    shopf=dict(fascia="#eeeeea", text="CHEMIST", ink="#1f5fb8", col="#2468c0", parts=(("w", 2), ("d", 1), ("w", 2))))
_rail = "#1b1c1e"
h((1185.1, 1027.4), "left of a cream pair: 2 storeys over a half basement, tall sashes, raised door, hipped slate roof, black railings", lift=.75, wall=R(CREAM), kind="x", up=[(.5, "tall")], garden=(.5, R("#cfc6ac"), _rail), gf=[("win", .3, "slim"), ("door", .78, "#2b2e33")], stacks=("L",))
h((1184.4, 1032.9), "right of the cream pair: canted raised-ground bay with moulded cornice, worn steps, black railings", lift=.75, wall=R(CREAM), up=[(.5, "tall")], garden=(.5, R("#cfc6ac"), _rail), gf=[("cant", .36, 1.8, {"top": 2.75, "cornice": .24}), ("door", .85, "#3a4a3f")], stacks=("R",))
for _p, _c, _n, _g in (((1187.4, 1031.1), "#93a3b3", "blue-grey", "seen"), ((1188.9, 1032.6), CREAM, "cream", "seen"), ((1187.8, 1038.6), "#cbb083", "sand", "seen")):
    h(_p, "plain rendered house, %s: one window above and one below, white panel door at the right up steps with a handrail, low brick wall" % _n, _g, lift=.7, wall=R(_c), up=[(.42, "c2")], stacks=("R",), garden=(.6, B("#8a5140"), _rail),
      gf=[("win", .32, "c2"), ("door", .82, DW)], cheek=B("#8a5140"))
h((1194.8, 1035.9), "club or office: brown brick upper floor with a white window, long white fascia, white ground floor with a wide window", m2=106, wall=B(BROWN), up=[(.5, "c3")], eaves=5.6, ridge=7.9, stacks=("R",), shopf=dict(fascia="#eeeeea", text="CLUB ROOMS", ink="#3b4148", col="#e4e4e0", parts=(("w", 3), ("d", 1))))

GROUP = "e4"       # ---------------------------------- s 829 to 893, either side of Wellington Road
asm(829.5, 835.6, "E", 7.4, 8.0, "white bay-window house behind a hedge", "part", wall=R(WHITE), up=[(.35, "c3"), (.82, "c1")], stacks=("L",), garden=(.8, R("#dedbd0")), gf=[("cant", .34, 2.1, {"top": 2.75}), ("door", .84, "#3b4a5c")])
def e4_glaz(F, x0, x1, z1, ev, sb):
    c, w = (x0 + x1) / 2, x1 - x0
    F.f("#ecebe4", [(c - w * .3, sb - .03, ev + .15), (c + w * .3, sb - .03, ev + .15), (c, sb - .03, ev + 2.15)])
    F.f((P + "glass", "#ffb060"), [(c - w * .26, sb - .05, ev + .24), (c + w * .26, sb - .05, ev + .24), (c, sb - .05, ev + 1.98)])
    for q in (-1, 1):
        F.beam("#ecebe4", (c + q * (w / 2 + .15), sb - .16, ev - .1), (c, sb - .16, ev + 3.0), .2, .06, always=True)
    F.box("#ecebe4", c - .04, c + .04, ev + .2, ev + 2.0, .08 - sb, sb, "FLR")
asm(837.0, 844.0, "E", 7.4, 9.0, "cream rendered 2.5-storey gable with a large triangular window under white barge boards", wall=R(CREAM), kind="y", eaves=5.5, ridge=8.5, up=[(.3, "c2"), (.7, "c2")], gf=[("win", .3, "c2"), ("win", .7, "c2")], extra=e4_glaz)
_c = find((1214.3, 1073.3))[2]
_ch = corner((1214.3, 1073.3), (1201.8, 1073.2), 1.6, 1.6)
_cb = _c[1]            # the shop front takes the whole side wall
h((1214.3, 1073.3), "corner shop, chemist: cream-tan render, hipped brown roof, white windows, bright blue front and white fascia on both faces, splayed corner with the door", splay=((1201.8, 1073.2), 1.6, 1.6), low=[(*_ch, 3.1), (_ch[1], _cb, 3.1)], wall=R("#dccaa4"), kind="hip", roof=C("#6b4a3a"), eaves=5.6, ridge=8.2, up=[(.2, "c2"), (.5, "c2"), (.8, "c2")],
  shopf=dict(fascia="#eeeeea", text="CHEMIST", ink="#1f5fb8", col="#2468c0", parts=(("w", 2), ("w", 2), ("w", 2))),
  extra=faces((*_ch, dict(fascia="#eeeeea", col="#2468c0", parts=(("d", 1),)), []), (_ch[1], _cb, dict(fascia="#eeeeea", text="CHEMIST", ink="#1f5fb8", col="#2468c0", parts=(("w", 2), ("w", 2), ("w", 1.4))), [(.28, 3.9, 1.2, 1.2), (.75, 3.9, 1.2, 1.2)])))
h((1223.3, 1071.3), "white bay-window terrace house", wall=R(WHITE), roof=C("#6b4a3a"), up=[(.3, "c3"), (.82, "c1")], stacks=("L",), garden=(.7, R("#dedbd0")), sb=.6, gf=[("cant", .34, 2.1, {"top": 2.75}), ("door", .84, DK)])
h((1221.8, 1080.2), "cream house with a red-brown brick ground-floor extension", wall=R(CREAM), gwall=B("#874c3a"), roof=C("#6b4a3a"), up=[(.5, "c3")], stacks=("R",), string="#6b4a3a", gf=[("win", .36, "c3", {"z": .9}), ("door", .82, DW)])
def e4_box(F, x0, x1, z1, ev, sb):
    F.box("#3a3d41", x0 + .35, x1 - .35, ev + .1, ev + 2.45, -(sb + .25), sb + 6.5, "FKLRT", always=True)
    F.box("#ecebe4", x0 + .25, x1 - .25, ev + 2.45, ev + 2.6, -(sb + .15), sb + 6.6, "FKLRTB", always=True)
    F.rect("#ecebe4", x0 + .8, x1 - .8, ev + .75, ev + 2.15, sb + .22)
    for i in range(3):
        w = (x1 - x0 - 1.76) / 3
        F.rect((P + "glass", "#ffb060"), x0 + .9 + w * i, x0 + .84 + w * (i + 1), ev + .83, ev + 2.07, sb + .2)
h((1229.7, 1076.7), "detached 1970s-type house, 3 storeys with the box dormer: dark brown brick, wide white 3-light windows, dark hipped roof, drive", wall=B("#5e4537"), kind="hip", roof=S("#3e4146"), eaves=5.8, ridge=8.9, up=[(.5, "c4")], gf=[("win", .34, "c3"), ("door", .82, DW)], extra=e4_box)
def e4_conv(F, x0, x1, z1, ev, sb):
    F.box("#e8c22a", x0, x1, ev - .02, ev + .42, .1, 0, "FLRT", always=True)
    if not T.FAR:
        F.box("#d9a520", x1 - 1.7, x1 - .15, 0, 1.95, .4, 0, "FLRT")
        for i in range(4):
            for j in range(5):
                F.rect("#c98f16", x1 - 1.66 + i * .37, x1 - 1.33 + i * .37, .08 + j * .37, .41 + j * .37, -.41)
h((1239.4, 1087.6), "one-storey flat-roofed convenience shop: red and yellow front, red fascia, white side wall, parcel lockers", wall=R(WHITE), kind="flat", eaves=3.45, parapet=.3, coping="#c22f28",
  shopf=dict(top=3.4, fascia="#c22f28", text="FOOD & NEWS", ink="#f4e9b0", col="#d8382e", fh=.7, size=.36, wall=("%spaint" % P, "#e2b92c"), parts=(("w", 2), ("d", 1.1), ("w", 2), ("p", 1.8))), extra=e4_conv)

GROUP = "e5"       # ---------------------------------- s 896 to 928: stucco and pebble-dash terrace
_solar = skylights((.24, .5, .76), .2, .8, .95, '#000000', '#16202e')
_old = lambda F, x0, x1, z1, ev, sb: None if T.FAR else [F.f("#16202e", [(a, sb + y, ev + .14 + .5 * y), (a + .9, sb + y, ev + .14 + .5 * y), (a + .9, sb + y + 1.3, ev + .14 + .5 * (y + 1.3)), (a, sb + y + 1.3, ev + .14 + .5 * (y + 1.3))]) for a in (x0 + .5, x0 + 1.45, x0 + 2.4) for y in (.5, 1.85)]
for _i, (_p, _c, _d, _n, _g) in enumerate((((1231.4, 1101.6), "#c9ab84", DW, "tan", "seen"), ((1234.5, 1104.4), WHITE, DK, "white", "seen"), ((1237.6, 1107.3), "#93a3b3", DW, "blue-grey", "seen"),
        ((1240.8, 1110.2), "#ddd6c4", "#5d2f2c", "stone", "part"), ((1243.9, 1113.0), "#8fa0b2", DW, "blue-grey", "seen"), ((1247.0, 1115.9), "#b0b2b1", DK, "grey", "seen"),
        ((1250.1, 1118.8), CREAM, "#36455c", "cream", "seen"), ((1253.2, 1121.7), "#e3d7b6", DW, "cream, solar panels", "seen"))):
    h(_p, "stucco or pebble-dash terrace house, %s: ground bay under a small tiled lean-to, brown tile roof, tall many-pot stack" % _n, _g, wall=R(_c), roof=C("#6b4a3a"), up=[(.36, "c3"), (.86, "c1")], sb=.6 if _i < 5 else 0.0, eaves=5.5,
      stacks=("L",) if _i % 2 == 0 else (), garden=(.7, B("#7d5a47") if _i % 3 else R("#dedbd0")), gf=[("square", .34, 1.9, {"top": 2.45, "cornice": .1}), ("door", .85, _d)],
      extra=seq(hood(0, 1, 2.6, .5, .62), _solar) if _i == 7 else hood(0, 1, 2.6, .5, .62))

GROUP = "e6"       # ---------------------------------- s 937 to 992, from Adelaide Road
_r = find((1258.9, 1149.8))[2]
def e6_gable(F, x0, x1, z1, ev, sb):
    c = _r
    E = T.Frame(c[1], c[2], (1268, 1143), F.y0)
    for t in (.16, .39, .62, .85):
        E.rect("#ecebe4", E.W * t - .5, E.W * t + .5, 3.3, 4.6, -.03)
        E.rect((P + "glass", "#000000"), E.W * t - .43, E.W * t + .43, 3.37, 4.53, -.045)
    E.rect("#2c4a37", E.W * .5 - .48, E.W * .5 + .48, 0, 2.1, -.03)
# the wide gable to the street stands across the acute corner: its line runs from the terrace to the side street
h((1258.9, 1149.8), "corner of Adelaide Road: long pinkish-cream rendered building, now homes; gable with white barge board and two pairs of white windows, dark green side door, brown tile roof", wall=R("#e3cdbb"), eaves=5.3, ridge=7.7, roof=C("#5c4034"),
  up=[(.3, "2c1"), (.75, "2c1")], gf=[("win", .3, "2c1"), ("win", .75, "2c1")], depth=9, extra=seq(e6_gable, gab(.5, 2.6, 2.2, R("#e3cdbb"), C("#5c4034"), back=3.0)))
for _i, (_p, _c, _w, _d, _n, _g) in enumerate((((1259.5, 1154.0), WHITE, R, DK, "white", "part"), ((1260.1, 1158.2), "#d8c3a2", R, DW, "pale tan", "seen"), ((1260.7, 1162.4), "#93a3b3", R, DW, "blue-grey", "seen"),
        ((1261.3, 1166.5), "#e6d59e", R, "#5d2f2c", "cream-yellow with a small gable", "seen"), ((1262.0, 1170.7), "#b0b2b1", R, DW, "grey", "seen"), ((1262.6, 1174.9), "#b39b62", K, DK, "yellow stock brick, brown lean-to", "seen"),
        ((1263.2, 1179.1), WHITE, R, "#2468c0", "white with bright blue trim", "seen"), ((1263.9, 1183.3), WHITE, R, DW, "white with an orange-red ornamental ridge gable", "seen"))):
    _t = "#2468c0" if _i == 6 else ("#dedbd0" if _i != 5 else "#d9cba4")
    _e = [hood(0, 1, 2.6, .5, .62)]
    if _i == 3: _e.append(gab(.36, 1.1, 1.3, R(_c), C("#6b4a3a"), back=1.6))
    if _i == 7: _e.append(gab(.5, 1.7, 2.0, R(_c), C("#b5502f"), "#c2562f", back=2.8, win=(.6, .8, True)))
    h(_p, "terrace house, %s: arched paired upper windows, ground bay under a continuous brown tiled lean-to" % _n, _g, wall=_w(_c), roof=C("#6b4a3a"), sb=.6, up=[(.36, "2sashr"), (.86, "slim")], head=_t, eaves=5.5, stacks=("R",) if _i % 2 else (),
      garden=(.6, B("#7d5a47")), gf=[("square", .34, 1.9, {"top": 2.45, "cornice": .1}), ("door", .85, _d)], extra=seq(*_e))
h((1269.0, 1182.5), "wider plain house in cream pebble-dash, tiled door hood, white windows", wall=R("#e2d8bb"), eaves=5.2, ridge=7.0, up=[(.22, "c3"), (.78, "c3")], roof=C("#6b4a3a"), garden=(.6, B("#7d5a47")), sb=0,
  gf=[("win", .2, "c3"), ("door", .5, DW, {"porch": C("#6b4a3a")}), ("win", .8, "c3")], stacks=("R",))

GROUP = "e7"       # ---------------------------------- s 997 to 1050, to Stopford Road
def e7_porch(F, x0, x1, z1, ev, sb):
    c = (x0 + x1) / 2
    for x in (c - .95, c + .83):
        F.beam("#6a5138", (x + .06, -.95, 0), (x + .06, -.95, 2.35), .12, always=True)
    for q in (-1, 1):
        e = [(c + q * 1.15, -1.1, 2.3), (c, -1.1, 3.05), (c, .0, 3.05), (c + q * 1.15, .0, 2.3)]
        F.f(S("#4c4f54"), e if q > 0 else e[::-1])
        F.beam("#6a5138", (c + q * 1.1, -1.08, 2.28), (c, -1.08, 3.0), .12, .08, always=True)
h((1278.1, 1206.0), "detached 3-bay house: grey-yellow brick, hipped slate roof, pale stone quoins and window surrounds, bright blue door under a timber gabled porch, low wall with railings", wall=K("#a69a78"), kind="hip", eaves=5.7, ridge=8.2, quoin=("#dcd6c4", "LR"), head="#dcd6c4", sb=0,
  up=[(.17, "sash2"), (.5, "sash2"), (.83, "sash2")], gf=[("win", .17, "sash2"), ("door", .5, "#1f62c8", {"surround": "#dcd6c4"}), ("win", .83, "sash2")], stacks=(.06, .94), garden=(.6, B("#8a5140"), _rail), extra=e7_porch)
_two = lambda c, trim="#e6e2d6", **k: {"two": True, "wall": c, "trim": trim, "top": 5.1, **k}
RO = "#b4532f"
for _p, _dx in (((1279.5, 1207.2), .84), ((1274.6, 1216.0), .16)):
    h(_p, "one of a tall bright red-orange brick pair: STEEP pointed gable with one small arched window, white stone bands, square bay, black doors side by side, white wall", wall=B(RO), eaves=6.0, sb=.6, up=[(_dx, "slim")], string="#e6e2d6", head="#e6e2d6", garden=(.7, R(WHITE)), stacks=("L",) if _dx > .5 else ("R",),
      gf=[("square", 1 - _dx + (.02 if _dx < .5 else -.02) + (.2 if _dx > .5 else -.2), 2.4, _two(B(RO))), ("door", _dx, DK, {"surround": "#e6e2d6"})], extra=gab(.5, 2.5, 4.2, B(RO), S("#4c4f54"), win=(.75, 1.1, True), band=(.25, 2.2), back=4.0))
h((1284.7, 1217.2), "red brick house with a lower gable and a canted 2-storey bay", wall=B("#a34a30"), eaves=5.8, sb=.6, up=[(.84, "slim")], head="#e6e2d6", garden=(.7, B("#a34a30")), stacks=("R",),
  gf=[("cant", .38, 2.4, _two(B("#a34a30"))), ("door", .84, "#2b3a4c", {"surround": "#e6e2d6"})], extra=gab(.38, 1.6, 2.4, B("#a34a30"), S("#4c4f54"), win=(.5, .7), back=3.0))
for _p, _d, _f in (((1278.8, 1225.8), DW, .38), ((1281.0, 1230.2), "#3b4a5c", .62)):
    h(_p, "cream-white rendered house, 2-storey white bay under a brown-edged gable", wall=R("#e9e3d0"), eaves=5.5, sb=.6, up=[(1.22 - _f if _f < .5 else .16, "slim")], garden=(.7, R("#dedbd0")), stacks=("R",) if _f > .5 else (),
      gf=[("cant", _f, 2.3, _two("#eeeeea")), ("door", .84 if _f < .5 else .16, _d)], extra=gab(_f, 1.7, 2.5, R("#e9e3d0"), C("#5c4034"), "#6b4a36", back=3.0))
_c = find((1290.4, 1241.1))[2]
_st = corner((1290.4, 1241.1), (1290.4, 1241.1), 2.8, 4.0, 92)
_sb = tuple(round(v, 2) for v in mix(_c[1], _c[2], .6))
h((1290.4, 1241.1), "corner of Stopford Road: pale blue rendered house-shop, white gable edge, hipped brown tile roof, white fascia, maroon ground floor on both faces, wide splayed corner", m2=92, splay=((1290.4, 1241.1), 2.8, 4.0), low=[(*_st, 3.1), (_st[1], _c[1], 3.1), (_c[1], _sb, 3.1)], wall=R("#b9d0de"), kind="hip", roof=C("#6b4a3a"), eaves=5.6, ridge=8.4, depth=7.5, up=[(.25, "c2"), (.75, "c2")],
  shopf=dict(fascia="#eeeeea", text="TILES & FLOORS", ink="#6d2a2e", col="#6d2a2e", parts=(("w", 2), ("w", 2))),
  extra=faces((*_st, dict(fascia="#eeeeea", text="FLOORS", ink="#6d2a2e", col="#6d2a2e", parts=(("w", 1.5), ("d", 1), ("w", 1.5))), [(.5, 3.9, 1.3, 1.2)]),
    (_c[1], _sb, dict(fascia="#eeeeea", text="TILES", ink="#6d2a2e", col="#6d2a2e", parts=(("w", 2), ("w", 2), ("w", 2))), [(.25, 3.9, 1.2, 1.2), (.75, 3.9, 1.2, 1.2)]),
    (_sb, _c[2], None, [(.3, 0.05, .95, 2.05, "#eceae4"), (.72, 1.0, 1.1, 1.2), (.5, 3.9, 1.1, 1.2)])))

GROUP = "e8"       # ---------------------------------- s 1068 to 1156, Stopford Road past Kimberley Road
h((1305.3, 1254.7), "corner: hipped house in grey-brown brick with cream bands, wide white windows, bright red door", m2=82, wall=K("#8f8066"), kind="hip", eaves=5.5, ridge=7.6, roof=S("#4c4f54"), string="#e3dabf", head="#e3dabf", sb=.5, up=[(.5, "c3")], gf=[("win", .32, "c3"), ("door", .84, "#c0302a")], garden=(.7, B(BROWN)))
_G = "#978769"
for _i, (_p, _bc, _d, _n) in enumerate((((1298.9, 1263.1), C("#93402f"), DW, "red tile hung bay"), ((1301.1, 1267.5), "#9c3a30", DW, "red painted bay"), ((1303.2, 1271.8), R(CREAM), DW, "cream bay"), ((1305.3, 1276.1), R(TAN), DW, "tan bay"),
        ((1307.5, 1280.4), R(CREAM), DW, "cream bay"), ((1309.6, 1284.7), R("#e9e6dc"), DK, "white bay with black trim"), ((1311.7, 1289.0), R(CREAM), DW, "cream bay"), ((1322.6, 1289.1), R(TAN), DW, "tan bay"), ((1316.7, 1297.3), R(TAN), DW, "tan rendered"))):
    _l = _i % 2 == 0            # doors in pairs
    _f = .37 if _l else .63
    h(_p, "long uniform Edwardian terrace: grey-brown stock brick, full-height bay under its own steep front gable with white barge boards and timber pattern, dark tile roof, many-pot stack; %s" % _n, wall=K(_G) if _i < 8 else R(TAN), eaves=5.6, roof=C("#4f3c35"), sb=.6, up=[(.86 if _l else .14, "slim")],
      stacks=("L",) if _l else (), garden=(.65, B(BROWN) if _i % 3 else R("#dedbd0")), gf=[("cant" if _i % 2 else "square", _f, 2.4, _two(_bc, "#1f2022" if _i == 5 else "#ecebe4")), ("door", .86 if _l else .14, _d, {"surround": "#ecebe4"})],
      extra=gab(_f, 1.75, 2.75, R("#eae7dc"), C("#4f3c35"), "#f0efea", frame="#3d342c" if _i % 3 else "#6b3b30", back=3.2))
_e = find((1318.8, 1301.3))[2]
h((1318.8, 1301.3), "corner of Kimberley Road, end of the terrace: tan render, 2 storeys, two bays with small red tile hoods, blank side with one window and a white door, brick wall", wall=R(TAN), eaves=5.7, ridge=8.4, roof=C("#4f3c35"), sb=.6, up=[(.24, "c3"), (.76, "c3")], stacks=("L",), garden=(.7, B(BROWN)),
  gf=[("cant", .24, 2.1, {"top": 2.5, "roof": C("#94402c"), "rise": .5}), ("door", .5, DW), ("cant", .76, 2.1, {"top": 2.5, "roof": C("#94402c"), "rise": .5})], extra=plates(_e[1], _e[2], [(.6, 3.5, .8, 1.1), (.75, 0, .95, 2.1, "#eceae4")]))
_e = find((1344.3, 1326.1))[2]
h((1344.3, 1326.1), "corner of Kimberley Road, S side: white 2-storey house, solar panels, bay, black trim; long blank white side wall with 2 windows", wall=R(WHITE), eaves=5.5, ridge=7.2, sb=0, up=[(.27, "c3"), (.75, "c2")], head="#1f2022", quoin=("#1f2022", "LR"), garden=(.6, .8, R("#dedbd0")),      # .6: further out its corner shut the pavement
  gf=[("cant", .27, 2.3, {"top": 2.7, "trim": "#1f2022"}), ("door", .72, DK, {"surround": "#1f2022"})], extra=seq(_solar, plates(_e[3], _e[0], [(.35, 3.5, .8, 1.0), (.7, 3.5, .8, 1.0)])))

# ================================================================ WEST SIDE, going up
GROUP = "w1"       # ---------------------------------- s 603 to 686, round Frederick Road
_S = (1063.3, 865.9)
def bandpair(F, x0, x1, z1, ev, sb):
    c = (x0 + x1) / 2
    F.box("#d9cfa8", c - .5, c + .5, 4.6, 5.5, .05 - sb, sb, "FLRT", always=True)
for _i, (_a, _b) in enumerate(((0, .2), (.2, .4), (.4, .6))):
    h(mix(*cut(_S, _a, _b)[:2], .5), "red-orange brick terrace: yellow brick quoins, white canted ground bay, slate roof, arched door, grey wall with an iron gate" + (", white end gable" if _i == 0 else ""), ring=cut(_S, _a, _b), src=_S, wall=B("#a8492f"), side=R(WHITE) if _i == 0 else B("#a8492f"), quoin=("#cbb069", "LR"), eaves=5.8, ridge=8.4, sb=.0, depth=9,
      up=[(.27, "sash"), (.75, "sash")], head="#cbb069", stacks=("L",), garden=(.7, R("#a9a9a4"), _rail), gf=[("cant", .68, 2.0, {"wall": "#ecebe4", "top": 2.7}), ("door", .2, DK if _i % 2 else "#5d2f2c", {"arch": "round", "surround": "#cbb069"})])
h(_S, "corner of Frederick Road: red-orange brick pair with a central brick gable, yellow quoins, date-stone panel, white windows with stone heads, canted bays, cream front walls", ring=cut(_S, .6, 1.0), src=_S, wall=B("#a8492f"), quoin=("#cbb069", "LR"), eaves=5.8, ridge=8.6, depth=9, sb=0,
  up=[(.15, "sash2"), (.4, "slim"), (.6, "slim"), (.85, "sash2")], head="#e0d8c4", stacks=("L", "R"), garden=(.7, R(CREAM)), gf=[("cant", .17, 2.2, {"wall": "#ecebe4", "top": 2.7}), ("door", .42, DW, {"surround": "#e0d8c4"}), ("door", .58, DW, {"surround": "#e0d8c4"}), ("cant", .83, 2.2, {"wall": "#ecebe4", "top": 2.7})],
  extra=seq(bandpair, gab(.5, 2.2, 2.7, B("#a8492f"), S(), win=(.8, .9), back=3.6)))
_S = (1107.7, 936.9)
def w1_corner(F, x0, x1, z1, ev, sb):
    # chamfered corner window upstairs at the Frederick Road end
    F.box("#ecebe4", x0, x1, 2.8, 3.05, .12 - sb, sb, always=True)
    T.bay(F, x1 - 1.35, 2.1, .5, 3.0, 5.2, K("#b99f63"), "#ecebe4", sb, foot=False, win=(.45, 1.35))
_u = lambda i: cut(_S, i / 10, (i + 1) / 10)
h((1080, 896), "corner of Frederick Road: yellow stock brick, chamfered bay window upstairs, white cornice band, white window and door, rendered tan side", ring=_u(0), src=_S, wall=K("#b99f63"), side=R(TAN), eaves=5.7, ridge=8.4, depth=9, up=[(.22, "sash")], gf=[("win", .7, "sash2"), ("door", .22, DW)], extra=w1_corner, stacks=("L",))
for _i, (_c, _n, _g) in enumerate((("#b4b5b3", "grey painted", "part"), ("#ab9159", "yellow stock brick", "seen"), ("#b39a60", "yellow stock brick", "seen"))):
    h((1080 + _i, 897), "2-storey canted bay house, %s: white windows, slate roof, stack, low wall and steps" % _n, _g, ring=_u(1 + _i), src=_S, lift=.35, wall=K(_c) if _i else B(_c), eaves=5.6, ridge=8.2, depth=9, sb=0, up=[(.18, "sash")], head="#e0d8c4", stacks=("L",), garden=(.8, K("#a18a58") if _i else R("#b4b5b3")),
      gf=[("cant", .64, 2.3, _two(K(_c) if _i else B(_c), "#e6e2d6")), ("door", .17, (DW, "#2b3a4c", "#5d2f2c")[_i], {"surround": "#e0d8c4"})])
h((1090, 910), "small shop: white fascia, bright blue front, yellow brick", ring=_u(4), src=_S, wall=K("#b99f63"), eaves=5.5, ridge=8.0, depth=9, up=[(.27, "sash"), (.73, "sash")], shopf=dict(fascia="#eeeeea", text="ALTERATIONS", ink="#1f5fb8", col="#2468c0"), stacks=("L",))
for _i, (_c, _d, _n) in enumerate((("#e2a9ae", "#2f69bd", "pink, blue front"), (CREAM, DW, "cream"), (WHITE, DW, "white"), ("#e6dcc0", DW, "cream"))):
    h((1092 + _i, 912), "house with a canted white first-floor bay, white door, raised orange-red brick stair block in front: %s" % _n, ring=_u(5 + _i), src=_S, lift=.5, wall=R(_c), gwall=R(_c) if _i else ("%spaint" % P, "#2f69bd"), eaves=5.5, ridge=8.0, depth=9, sb=0, up=[(.58, "oriel", 2.2, {"wall": "#eeeeea", "trim": "#dedbd0"})], stacks=("L",) if _i % 2 else (),
      garden=(1.3, B("#b4532f")), cheek=B("#b4532f"), gf=[("win", .64, "c3", {"z": .8}), ("door", .18, _d)])
h((1099, 925), "end house by Jeyes Road: cream render, no bay", ring=_u(9), src=_S, wall=R(CREAM), eaves=5.5, ridge=8.0, depth=9, up=[(.27, "sash"), (.75, "sash")], gf=[("win", .66, "sash2"), ("door", .2, DW)], stacks=("R",))

GROUP = "w2"       # ---------------------------------- s 698 to 757, the parade between Jeyes and Windmill Roads
_w0, _w = 698.4, 4.55
def awn(F, x0, x1, z1, ev, sb):
    # side awning towards Jeyes Road
    return
_white = "#eeeeea"
for _i, (_c, _look, _k) in enumerate((
        (WHITE, "end shop by Jeyes Road, dark green shutter, side awning", dict(shopf=dict(fascia="#2b4a38", text="FRUIT & VEG", parts=(("s", 3), ("d", 1)), shut="#2f5a42", col="#dcdad2"), up=[(.28, "sash"), (.72, "sash")], stacks=("R",))),
        (_white, "steep white-boarded front gable over a red awning and red fascia", dict(shopf=dict(fascia="#b32a2a", text="BUTCHER", awning="#b32a2a", col="#e4e4e0"), up=[(.5, "c2")], extra=gab(.5, 2.1, 2.9, W("#eeeeea"), S(), win=(.8, .9), back=3.4))),
        (WHITE, "white, dark fascia, orange frames", dict(shopf=dict(fascia="#2c3034", text="CURTAINS", col="#d0702c"), up=[(.28, "sashr"), (.72, "sashr")], stacks=("L",))),
        (WHITE, "white with a dormer and a red shutter", dict(shopf=dict(fascia="#e4e4e0", text="ELECTRICAL", ink="#a92f2c", parts=(("s", 3), ("d", 1)), shut="#b32a2a", col="#dcdad2"), up=[(.28, "sash"), (.72, "sash")], dormers=(.5,))),
        ("#1f2a44", "dark navy all over, orange sign", dict(shopf=dict(fascia="#d8782a", text="TAKEAWAY", ink="#1b1c1e", col="#1f2a44"), up=[(.28, "sash"), (.72, "sash")], stacks=("L",))),
        ("#e6e4da", "pale, white fascia", dict(shopf=dict(fascia="#eeeeea", text="PHONE REPAIRS", ink="#3b4148", col="#cfd2d3"), up=[(.28, "sashr"), (.72, "sashr")])),
        (CREAM, "red shop front", dict(shopf=dict(fascia="#a92f2c", text="POST & PARCELS", col="#b32a2a"), up=[(.28, "sash"), (.72, "sash")], stacks=("L",))),
        (CREAM, "cream, dark small fascia", dict(shopf=dict(fascia="#2c2a28", text="BAKER", col="#e4dcc4", fh=.42), up=[(.28, "sashr"), (.72, "sashr")], stacks=("R",))))):
    asm(_w0 + _w * _i, _w0 + _w * (_i + 1), "W", 9.0, 8.8, "parade shop with rooms above, slate roof: " + _look, wall=R(_c), eaves=5.6, ridge=8.1, **_k)
_m = find((1131.2, 979.7))[2]
def w2_gable(F, x0, x1, z1, ev, sb):
    # wide low gable and boards on the Windmill Road side
    E = T.Frame(_m[1], _m[3], (1124, 988), F.y0)
    L = E.W
    E.f(R(CREAM), [(0, -.03, ev - .3), (L, -.03, ev - .3), (L / 2, -.03, ev + 1.7)])
    for t in (.33, .67):
        E.rect("#ecebe4", L * t - .5, L * t + .5, 3.6, 4.7, -.05)
        E.rect((P + "glass", "#000000"), L * t - .43, L * t + .43, 3.67, 4.63, -.07)
    for t, c in ((.2, "#c9cfd2"), (.5, "#e4e4e0"), (.8, "#c9cfd2")):
        E.box(c, L * t - 1.4, L * t + 1.4, 1.2, 2.5, .08, 0, "FLRT", always=True)
    E.text("REPAIRS", L * .5, 1.85, .1, .45, "#a92f2c", 2.5)
h((1131.2, 979.7), "corner of Windmill Road: cream rendered shop, wide low-pitched gable and two small windows to the side street, repair-trade boards, red shutters and fascia", wall=R(CREAM), eaves=5.2, ridge=6.6, roof=S("#6b6156"), depth=9, up=[(.27, "c2"), (.73, "c2")],
  shopf=dict(fascia="#b32a2a", text="TV & AUDIO REPAIRS", ink="#f2f0ea", col="#a92f2c", parts=(("s", 2), ("d", 1), ("s", 2)), shut="#b32a2a"), extra=w2_gable)

GROUP = "w3"       # ---------------------------------- s 775 to 843, Windmill Road to the footpath
_o = find((1132.6, 1020.3))[2]
def w3_tiles(F, x0, x1, z1, ev, sb):
    F.box(C("#8a4634"), x0 + .5, x1 - .5, 2.55, 3.55, .06 - sb, sb, "FLRTB", always=True)
h((1132.6, 1020.3), "detached 1930s-60s type house: red-brown brick, hipped brown roof, white 4-light windows, hung-tile panel between the floors, low fence and clipped shrubs", wallline=(_o[0], _o[11]), wall=B("#874c3a"), kind="hip", eaves=5.3, ridge=7.6, roof=C("#5f4336"), depth=9, up=[(.25, "c4"), (.78, "c2")],
  gf=[("win", .27, "c4", {"z": .85}), ("door", .72, DW, {"porch": C("#5f4336")})], stacks=("R",), garden=(.6, B("#874c3a")), extra=w3_tiles)
_A, _B, _C2, _D, _E = (1153.4, 1028.6), (1158.2, 1028.4), (1168.3, 1048.6), (1168.5, 1051.4), (1165.4, 1051.6)
_b1, _bk1, _bk2 = (1161.4, 1034.8), (1153.8, 1035.0), (1154.8, 1051.9)
# the mapped front stands up to 1.2 m inside the 8.5 m carriageway the game draws: the front is set back to leave a footway
_B, _b1, _C2, _D = (back_to(q) for q in (_B, _b1, _C2, _D))
WMC = (1153.4, 1028.6)
def moulded(t, w, z, hh, glazed):
    def f(F, x0, x1, z1, ev, sb):
        c = x0 + (x1 - x0) * t
        F.box("#dedbd0", c - w / 2 - .22, c + w / 2 + .22, z - .18, z + hh + .2, .06 - sb, sb, "FLRTB", always=True)
        F.box("#dedbd0", c - w / 2 - .34, c + w / 2 + .34, z + hh + .2, z + hh + .38, .2 - sb, sb, always=True)
        F.rect((P + "glass", "#ffb060") if glazed else "#d2cfc4", c - w / 2, c + w / 2, z, z + hh, sb - .075)
        if glazed and not T.FAR:
            for i in (1, 2):
                F.rect("#dedbd0", c - w / 2 + w * i / 3 - .04, c - w / 2 + w * i / 3 + .04, z, z + hh, sb - .09)
            F.rect("#dedbd0", c - w / 2, c + w / 2, z + hh * .68, z + hh * .68 + .07, sb - .09)
    return f
h(WMC, "club or former public house, N part: white, 2 storeys, one tall 3-light window, one blocked window, white quoins, two brick stacks, red door on the Rock Avenue side", ring=[_A, _B, _b1, _bk1], src=WMC, wall=R(WHITE), eaves=6.4, ridge=8.4, kind="hip", quoin=("#dedbd0", "LR"), up=[], gf=[], stacks=("L", "R"),
  extra=seq(moulded(.33, 1.9, 1.0, 2.9, True), moulded(.77, 1.1, 1.2, 2.4, False), plates(_A, _B, [(.5, 0, 1.0, 2.1, "#6d2a2e")])))
def w3_bush(F, x0, x1, z1, ev, sb):
    F.box("#dedbd0", x0, x1, .0, .35, .06, 0, "FT", always=True)
    F.box("#dedbd0", x0, x1, 4.35, 4.55, .16, 0, always=True)
    if not T.FAR:
        ball(F, x0 + 6, .3, 5.4, .55, "#4a6b35", 6, 4)
    F.box("#26282b", x0 + 9.4, x0 + 10.9, 0, 2.5, .05, 0, "FLRT", always=True)
    F.box("#2c3034", x0 + 6.6, x0 + 13.4, 3.45, 4.1, .1, 0, "FLRTB", always=True)
    F.text("WORKING MEN'S CLUB", x0 + 10, 3.78, .115, .36, "#e6e2d6", 6.2)
h(WMC, "long white painted one-storey hall side: parapet about 5 m, blocked and glazed windows in moulded stone surrounds, rusticated quoins, a bush on the parapet", ring=[_b1, _C2, _D, _E, _bk2, _bk1], src=WMC, wallline=(_b1, _C2), wall=R(WHITE), kind="flat", eaves=4.5, parapet=.5, coping="#dedbd0", quoin=("#dedbd0", "LR"), depth=30, up=[], gf=[],
  extra=seq(w3_bush, *[moulded(t, 1.5, 1.0, 2.0, g) for t, g in ((.09, False), (.24, True), (.38, False), (.8, True), (.93, False))]))
def w3_mans(F, x0, x1, z1, ev, sb):
    for t in (.17, .5, .83):
        F.dormer(x0 + (x1 - x0) * t, sb + .35, ev + .35, 1.2, 1.35, roof=S("#3e4146"))
h(WMC, "3-storey modern flats: cream render, slate mansard with small dormers, black iron gates; set back", ring=[_E, (1166.2, 1064.4), (1167.8, 1067.8), (1168.0, 1070.6), (1156.0, 1071.3), _bk2], src=WMC, wallline=(_E, (1166.2, 1064.4)), wall=R("#e6dcc4"), st=3, kind="mansard", roof=S("#4c4f54"), eaves=7.6, ridge=10.4, depth=10,
  up=[(.17, "c2"), (.5, "c2"), (.83, "c2")], up2=[(.17, "c2"), (.5, "c2"), (.83, "c2")], gf=[("win", .17, "c2"), ("door", .5, "#3a4048", {"w": 1.4, "glazed": .6}), ("win", .83, "c2")],
  extra=seq(w3_mans, *[plates(a, b, [(t, z, w, 1.25) for t in ts for z in (.9, 3.7, 6.2)] + [(.5, 2.85, math.dist(a, b) - .02, .16, "#cfc6ac"), (.5, 5.45, math.dist(a, b) - .02, .16, "#cfc6ac")])
     for a, b, ts, w in (((1166.2, 1064.4), (1167.8, 1067.8), (.5,), 1.1), ((1168.0, 1070.6), (1156.0, 1071.3), (.14, .38, .62, .86), 1.15), ((1156.0, 1071.3), _bk2, (.1, .3, .5, .7, .9), 1.15))]))
h((1176.3, 1064.2), "detached red-brown brick house, once a shop: white-boarded front gable, 2 upper windows, white shop front with a wide small-paned window, black railings", wall=B("#874c3a"), kind="y", eaves=4.9, ridge=7.0, up=[(.25, "c2"), (.75, "c2")], roof=C("#5f4336"),
  gf=[("win", .38, "c4", {"z": .6, "h": 1.7}), ("door", .84, DW)], garden=(.35, B("#874c3a"), _rail), sb=0, extra=lambda F, x0, x1, z1, ev, sb: [F.f(W("#eeeeea"), [(x0, -.03, ev), (x1, -.03, ev), ((x0 + x1) / 2, -.03, ev + 1.95)]), F.box("#ecebe4", x0, x1, 2.55, 2.95, .1, 0, always=True)])

GROUP = "w4"       # ---------------------------------- s 844 to 896: raised terrace, not in the map
_hh = .7
def w4_ext(F, x0, x1, z1, ev, sb):
    # one-storey flat-roofed rendered front extension right on the pavement
    d = 2.6
    F.box(R(CREAM), x0, x1, -_hh - .9, 2.1, d, 0, "FLRT", always=True)
    F.box("#dedbd0", x0 - .04, x1 + .04, 2.1, 2.25, d + .06, 0, "FLRTB", always=True)
    for t in (.62, .78, .92):
        c = x0 + (x1 - x0) * t
        F.rect("#ecebe4", c - .33, c + .33, .55, 1.4, -d - .02)
        F.rect((P + "glass", "#000000"), c - .27, c + .27, .61, 1.34, -d - .035)
    F.box("#eceae4", x0 + 1.5, x0 + 2.4, -_hh, 1.35, d + .04, 0, "FLRT", always=True)
    F.box("#7a2c2a", x0 + .15, x0 + 1.1, -_hh, 1.0, d + .04, 0, "FLRT", always=True)
asm(844.6, 850.0, "W", 9.6, 8.5, "cream end house with a one-storey flat-roofed rendered front extension on the pavement: 3 small windows, white door, dark red gate", lift=0.0, wall=R(CREAM), eaves=6.0, ridge=8.4, sb=0, up=[(.27, "c2"), (.75, "c2")], gf=[], stacks=("R",), extra=lambda F, *a: w4_ext(F, *a))
asm(850.0, 854.8, "W", 9.6, 8.5, "pale YELLOW painted-brick house: 2 upper sashes, white toothed quoins, white door at the left up steps, 4-light ground window", lift=_hh, wall=B("#e9dc9c"), quoin=("#eeeeea", "LR"), eaves=5.6, ridge=8.0, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("win", .66, "c4", {"w": 2.1}), ("door", .18, DW)], garden=(.9, R("#e3dabf")))
for _i, (_a, _c) in enumerate(((854.8, CREAM), (859.2, "#e6dcc0"))):
    asm(_a, _a + 4.4, "W", 9.6, 8.5, "cream rendered terrace on a raised ground floor: white 3-light windows, outside steps with solid rendered sides, low rendered wall", lift=_hh, wall=R(_c), eaves=5.6, ridge=8.0, sb=0, up=[(.5, "c3")], gf=[("win", .66, "c3"), ("door", .18, DW)], garden=(.9, R("#e3dabf")), cheek=R(CREAM), stacks=("L",) if _i else ())
_terr = lambda c, d, bay=None, **k: dict(dict(lift=_hh, wall=c, eaves=5.7, ridge=8.2, sb=0, up=[(.27, "sash"), (.73, "sash")], head="#e6e2d6", garden=(.9, R("#e3dabf")), cheek=R("#dedbd0"),
      gf=[("cant", .66, 2.0, bay) if bay else ("win", .66, "sash2"), ("door", .18, d, {"surround": "#e6e2d6"})]), **k)
for _i, (_c, _n, _k) in enumerate((
        (B(WHITE), "white painted", _terr(B(WHITE), DW)), (B(CREAM), "cream painted", _terr(B(CREAM), "#5d2f2c", stacks=("L",))), (B("#e0d3b0"), "cream painted", _terr(B("#e0d3b0"), DW)),
        (B("#b3a9bd"), "lilac-grey painted", _terr(B("#b3a9bd"), DK, stacks=("L",))), (B(TAN), "tan bay", _terr(B(TAN), DW, {"wall": R(TAN), "top": 2.7})), (B("#8a4a3c"), "red-brown bay", _terr(B("#8a4a3c"), DK, {"wall": R("#8a4a3c"), "top": 2.7}, stacks=("L",))),
        (K("#8f7a4d"), "dark yellow-brown stock brick, canted cream bay with white quoins, arched dark door", _terr(K("#8f7a4d"), DK, {"wall": R(CREAM), "top": 2.7}, quoin=("#e6e2d6", "R"))))):
    asm(863.6 + _i * 4.65, 868.25 + _i * 4.65, "W", 9.6, 8.5, "long raised terrace, 2 bays, white stone window surrounds, steps with rendered sides, slate roof: " + _n, **_k)

GROUP = "w5"       # ---------------------------------- s 896 to 948
_dw = "#1f2022"
h((1210.5, 1121.4), "end of the stock brick terrace: dark yellow-brown, dark brown-framed windows, arched dark door", "part", **_terr(K("#8f7a4d"), DK, frame="#4a382c", stacks=("L",)))
for _p, _c, _n in (((1213.3, 1124.5), WHITE, "white"), ((1216.8, 1131.4), "#dfe0dc", "pale grey")):
    h(_p, "%s rendered house with BLACK stepped window heads, stone block wall" % _n, "seen", lift=_hh, wall=R(_c), head=_dw, eaves=5.6, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("win", .66, "sash2"), ("door", .18, DW, {"surround": _dw})], garden=(1.1, Q("#b5ae9c")), stacks=("L",) if _n == "white" else ())
h((1218.4, 1134.4), "raised house, grey, black door, stone and brick piers", lift=_hh, wall=R("#a9abad"), eaves=5.6, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("win", .66, "sash2"), ("door", .18, DK)], garden=(1.0, Q("#b5ae9c")), stacks=("L",))
h((1219.4, 1135.5), "raised house, cream, black door, stone and brick piers", lift=_hh, wall=R(CREAM), eaves=5.6, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("win", .66, "sash2"), ("door", .18, DK)], garden=(1.0, B("#8a5140")))
h((1234.9, 1131.3), "raised end house: olive-brown render, white bay, black door", lift=_hh, wall=R("#7d7654"), eaves=5.6, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("cant", .66, 2.0, {"wall": "#eeeeea", "top": 2.7}), ("door", .18, DK)], garden=(1.0, Q("#b5ae9c")), stacks=("L",))
for _i, (_c, _n) in enumerate((("#b0b4cf", "lilac-blue"), (WHITE, "white"))):
    _f = .32 if _i == 0 else .68           # twin doors in the middle of the pair
    asm(935.6 + 5.3 * _i, 940.9 + 5.3 * _i, "W", 9.4, 8.5, "semi-detached pair in textured block-pattern cladding: %s, ground bay, twin arched doorways in the middle, steps, orange-red brick front wall" % _n, lift=.6, wall=R(_c), side=R(_c), eaves=5.6, ridge=8.1, sb=0, up=[(.27, "c2"), (.73, "c2")],
        gf=[("cant", 1 - _f if _i == 0 else .32, 2.1, {"wall": R(_c), "top": 2.7}), ("door", .13 if _i == 0 else .87, DW, {"arch": "round", "surround": "#dedbd0"})], garden=(1.0, B("#b4532f")), stacks=("R",) if _i == 0 else ("L",))

GROUP = "w6"       # ---------------------------------- s 949 to 1002, to Montgomery Road
asm(949.4, 954.2, "W", 9.3, 8.5, "pale stone-coloured house with a 2-storey canted bay", lift=.5, wall=R("#d6cdb8"), eaves=5.7, ridge=8.2, sb=0, up=[(.18, "sash")], gf=[("cant", .64, 2.3, _two(R("#d6cdb8"))), ("door", .17, DK)], garden=(.9, R("#cfc6ac")), stacks=("L",))
for _i in (0, 1):
    asm(954.2 + 4.5 * _i, 958.7 + 4.5 * _i, "W", 9.3, 8.5, "red-orange brick flat-fronted house, 3-light windows (post-war rebuild)", lift=.5, wall=B("#a9502f"), eaves=5.5, ridge=7.7, sb=0, up=[(.5, "c3")], gf=[("win", .64, "c3"), ("door", .18, DW)], garden=(.9, B("#a9502f")), roof=C("#6b4a3a"), stacks=("L",) if _i else ())
def w6_cols(F, x0, x1, z1, ev, sb):
    c = x0 + (x1 - x0) * .64
    F.box("#a9cbe0", x0 + .2, x1 - .2, 2.62, 2.85, .75, 0, always=True)
    for x in (c - 1.15, c + 1.0):
        F.box("#a9cbe0", x, x + .15, -.9, 2.62, .72, -.55, "FKLR", always=True)
asm(963.2, 967.7, "W", 9.2, 8.5, "terrace house, plain white", "unseen", lift=.6, wall=R(WHITE), eaves=5.6, ridge=8.1, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("win", .64, "sash2"), ("door", .18, DK)], garden=(1.0, Q("#a59f8f")))
asm(967.7, 972.2, "W", 9.1, 8.5, "brown brick over a white ground floor, pale blue bay columns and hood", lift=.6, wall=B(BROWN), gwall=R(WHITE), eaves=5.6, ridge=8.1, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("cant", .64, 1.9, {"wall": "#eeeeea", "top": 2.6, "cornice": .05}), ("door", .16, DW)], garden=(1.0, Q("#a59f8f")), extra=w6_cols, stacks=("L",))
h((1234.3, 1178.1), "cream stucco with incised blockwork lines, moulded bay cornice, arched white door", lift=.6, wall=R(CREAM), eaves=5.7, sb=0, up=[(.27, "sash"), (.73, "sash")], gf=[("cant", .64, 2.0, {"cornice": .28, "top": 2.7}), ("door", .17, DW, {"arch": "round", "surround": "#efe6c6"})], garden=(1.0, Q("#a59f8f")),
  extra=lambda F, x0, x1, z1, ev, sb: None if T.FAR else [F.rect("#cfc3a2", x0, x1, z, z + .025, -.004) for z in (.35, .7, 1.05, 2.98, 3.2, 5.15, 5.4)])
for _i, (_c, _bw, _d, _n, _a) in enumerate(((K("#b39a60"), R(CREAM), DK, "yellow stock brick, cream canted bay, arched dark door", "round"), (B("#b3a9bd"), R("#b3a9bd"), DW, "lilac-grey", ""), (B("#9c4a34"), "#9c3a30", DW, "red brick, red-painted bay", ""), (R(TAN), R(TAN), DW, "tan bay house", ""))):
    asm(978.0 + 4.6 * _i, 982.6 + 4.6 * _i, "W", 9.3, 8.5, "terrace on raised ground, rock-faced block wall, stepped path, half basement: " + _n, lift=.6, wall=_c, eaves=5.7, ridge=8.2, sb=0, head="#e6e2d6", up=[(.27, "sash"), (.73, "sash")], gf=[("cant", .64, 2.0, {"wall": _bw, "top": 2.7}), ("door", .17, _d, {"arch": _a, "surround": "#e6e2d6"})], garden=(1.0, Q("#a59f8f")), stacks=("L",) if _i % 2 else ())

GROUP = "w7"       # ---------------------------------- s 1007 to 1085, Montgomery Road to the lane
_blk = "#1f2022"
def hb(p0, look, wall, seen="seen", bay=None, door=DW, arch="round", trim="#dedbd0", two=False, lift=.75, **k):
    """House over a half basement, door on the left (the higher-s side) up a stair."""
    g = [("cant", .64, 2.2, dict(_two(bay, trim)) if two else {"wall": bay, "trim": trim, "top": 2.7}) if bay else ("win", .64, "sash2"), ("door", .17, door, {"arch": arch, "surround": trim})]
    h(p0, look, seen, lift=lift, **dict(dict(wall=wall, eaves=5.6, sb=0, head=trim, up=[(.17, "sash")] if two else [(.27, "sash"), (.73, "sash")], gf=g, garden=(1.2, R("#dedbd0")), cheek=R("#dedbd0")), **k))
hb((1255.5, 1216.3), "corner of Montgomery Road: white, heavy black toothed quoins", R(WHITE), bay=R(WHITE), trim=_blk, quoin=(_blk, "LR"), stacks=("R",))
hb((1257.5, 1220.4), "pinkish-tan, dark green sills, small square bay with a brown cornice, black arched door", R("#d3ab92"), door=DK, sill="#2c4a37", trim="#e3cdbb", gf=[("square", .64, 1.9, {"wall": R("#d3ab92"), "trim": "#5c4034", "top": 2.6}), ("door", .17, DK, {"arch": "round", "surround": "#e3cdbb"})])
hb((1259.5, 1224.5), "cream, full 2-storey canted bay, white arched door up a steep stair with an iron handrail", R(CREAM), bay=R(CREAM), two=True, stacks=("L",))
hb((1261.5, 1228.6), "white, paired arched porches, black trim", R(WHITE), trim=_blk)
hb((1263.6, 1232.6), "white, black toothed quoins, black base wall; blank cream gable to the lane", R(WHITE), trim=_blk, quoin=(_blk, "LR"), plinth=_blk, side=R(CREAM), stacks=("L",))
hb((1259.1, 1241.4), "white with bright BLUE quoins and wedge heads, arched door, 2-storey bay", R(WHITE), bay=R(WHITE), two=True, trim="#2468c0", quoin=("#2468c0", "LR"))
hb((1267.9, 1242.0), "white, 2-storey canted bay", R(WHITE), bay=R(WHITE), two=True, stacks=("L",), door="#3b4a5c")
hb((1269.8, 1245.6), "stone-beige, 2-storey canted bay, dark red arched door", R("#d2c6ac"), bay=R("#d2c6ac"), two=True, door="#6d2a2e")
hb((1271.5, 1248.8), "cream, ground bay", R(CREAM), bay=R(CREAM), stacks=("L",))
hb((1273.5, 1252.7), "pinkish-tan, ground bay, black arched door", R("#d9b9a2"), bay=R("#d9b9a2"), door=DK)
h((1275.5, 1256.5), "narrow dark infill with a wide brown boarded garage door", wall=R("#5a5048"), kind="flat", eaves=3.3, parapet=.2, coping="#3a3530", up=[], gf=[], extra=lambda F, x0, x1, z1, ev, sb: [F.box(W("#6b4a34"), x0 + .5, x1 - .5, -.1, 2.35, .05, 0, "FLRT", always=True), F.box("#4a3324", x0 + .4, x1 - .4, 2.35, 2.5, .08, 0, "FTB")])
hb((1277.4, 1260.3), "yellow-ochre bay house", R("#cfa552"), bay=R("#cfa552"), arch="", stacks=("L",))
def w7_red(F, x0, x1, z1, ev, sb):
    F.box("#b0322d", x0, x1, 2.8, 2.95, .1, 0, "FTB", always=True)
h((1264.9, 1271.5), "white house with a RED painted ground floor and red gable trim (map: a place of worship in a converted house)", wall=R(WHITE), gwall=("%spaint" % P, "#b0322d"), lift=.4, kind="y", eaves=5.3, ridge=7.6, depth=9, sb=0, up=[(.5, "c2")], gf=[("win", .66, "sash2"), ("door", .2, DW)],
  extra=seq(w7_red, lambda F, x0, x1, z1, ev, sb: [F.beam("#b0322d", ((x0 + x1) / 2 + q * ((x1 - x0) / 2 + .15), -.2, ev - .1), ((x0 + x1) / 2, -.2, ev + 2.3), .2, .06, always=True) for q in (-1, 1)]))
hb((1275.4, 1271.9), "house blurred in the picture: plain white terrace house", R("#e6e4da"), "unseen", stacks=("L",))
hb((1284.5, 1273.0), "white terrace house, black trim", R(WHITE), trim=_blk, bay=R(WHITE), door=DK)
hb((1286.4, 1277.3), "end house by the lane: cream bay, grey stone-like end wall", R("#dcd6c6"), bay=R(CREAM), side=Q("#9a9a94"), stacks=("L",))

GROUP = "w8"       # ---------------------------------- s 1089 to 1151, to Byron Road
hb((1292.6, 1289.7), "tall white rendered house: steep red-tiled front gable, 2-storey bay, dark green cornice lines", R(WHITE), bay=R(WHITE), two=True, trim="#2c4a37", eaves=5.8, extra=gab(.6, 1.75, 3.0, R(WHITE), C("#a5452f"), "#eeeeea", win=(.6, .8), back=3.4), roof=C("#a5452f"))
for _p, _d in (((1294.6, 1293.9), DK), ((1296.5, 1297.9), "#a5622f")):
    hb(_p, "one of a matched PAIR in white with black trim: 2-storey canted bay, black wedge window heads, black toothed quoins, arched doorway up high steps with solid sloping sides", R(WHITE), bay=R(WHITE), two=True, trim=_blk, quoin=(_blk, "LR"), door=_d, stacks=("L",) if _d != DK else ())
def canopy(c):
    return hood(.05, .95, 2.65, .45, .95, C(c))
hb((1298.5, 1302.1), "white house, square bay, brown canopy", R(WHITE), gf=[("square", .64, 2.0, {"top": 2.5, "cornice": .1}), ("door", .17, DW)], extra=canopy("#5c4034"))
hb((1300.4, 1306.1), "brown brick, white quoins, white bay", B(BROWN), bay="#eeeeea", quoin=("#eeeeea", "LR"), arch="", stacks=("L",), garden=(1.0, B(BROWN), _rail))
hb((1302.4, 1310.3), "white with quoins", R(WHITE), quoin=("#cfcabb", "LR"), arch="", garden=(1.0, Q("#a2a29c")))
hb((1304.4, 1314.4), "white, dark windows, brown lean-to hood joined with the next", R(WHITE), frame="#3a3d41", arch="", gf=[("square", .64, 2.0, {"top": 2.5, "cornice": .1, "frame": "#3a3d41"}), ("door", .17, DK)], extra=canopy("#5c4034"), stacks=("L",))
hb((1306.4, 1318.5), "white, dark windows, brown lean-to hood joined with the last", R("#e6e4da"), frame="#3a3d41", arch="", gf=[("square", .64, 2.0, {"top": 2.5, "cornice": .1, "frame": "#3a3d41"}), ("door", .17, DK)], extra=canopy("#5c4034"))
hb((1308.4, 1322.7), "grey-buff house", R("#bdb5a2"), arch="", stacks=("L",))
hb((1310.3, 1326.7), "white house", R(WHITE), arch="", bay=R(WHITE), garden=(1.0, Q("#a2a29c"), _rail))
hb((1312.2, 1330.7), "red brick, partly painted", B("#9c4a34"), arch="", stacks=("L",), garden=(1.0, B(BROWN)))
hb((1314.2, 1334.9), "white bay house", R(WHITE), arch="", bay=R(WHITE))
_y = find((1306.2, 1338.7))[2]
def w8_mod(F, x0, x1, z1, ev, sb):
    for x in (x0, x1 - .5):
        F.box(B("#93432f"), x, x + .5, -.9, ev - .1, .04, 0, "FLR", always=True)
    for z in (2.65, 5.25):
        F.box(B("#93432f"), x0, x1, z, z + .3, .04, 0, "FTB", always=True)
    skylights((.16, .39, .62, .85), .26, .62, .95)(F, x0, x1, z1, ev, sb)
h((1306.2, 1338.7), "corner of Byron Road: modern block, 2 storeys and a roof floor: yellow-brown brick, red brick corners and bands, small brown windows, brown tile roof with rooflights, low red-brown wall", wall=K("#b39a60"), eaves=5.7, ridge=8.7, roof=C("#6b4a3a"), frame="#4a382c", sb=0, up=[(.2, "c1"), (.5, "c2"), (.8, "c1")],
  gf=[("win", .2, "c1"), ("door", .5, "#4a382c", {"w": 1.2, "glazed": .6}), ("win", .8, "c1")], garden=(.7, B("#874c3a")), extra=seq(w8_mod, plates(edge(_y, (1313.5, 1343.8))[0], edge(_y, (1313.5, 1343.8))[1], [(t, z, .75, 1.05) for t in (.2, .5, .8) for z in (1.0, 3.6)], frame="#4a382c")))

GROUP = "w9"       # ---------------------------------- s 1157 to 1196: the school
_q = find((1303.9, 1364.7))[2]
_n = unit(-(1397.1 - 1374.0), 1332.3 - 1307.3)            # from the front of the main range inwards
_in = lambda p, d: (round(p[0] + _n[0] * d, 2), round(p[1] + _n[1] * d, 2))
_ym = max(ter(*p) for p in _q) + .1
SCHOOL = (1303.9, 1364.7)
def tallwin(cs, z, w, hh, col="#ecebe4"):
    def f(F, x0, x1, z1, ev, sb):
        for t in cs:
            o = T.Op(x0 + (x1 - x0) * t, w, z, hh, "round")
            F.f(col, [(o.x0 - .12, sb - .04, z - .12), (o.x1 + .12, sb - .04, z - .12), (o.x1 + .12, sb - .04, o.z1)] + [(a, sb - .04, b) for a, b in o.curve(.12)] + [(o.x0 - .12, sb - .04, o.z1)])
            F.pane((P + "glass", "#000000"), o, sb - .055)
            if not T.FAR:
                for i in (1, 2):
                    F.rect(col, o.x0 + w * i / 3 - .03, o.x0 + w * i / 3 + .03, z, o.z1, sb - .07)
                for i in (1, 2, 3):
                    F.rect(col, o.x0, o.x1, z + hh * i / 3 - .03, z + hh * i / 3 + .03, sb - .07)
    return f
def turret(t, y):
    def f(F, x0, x1, z1, ev, sb):
        c, z = x0 + (x1 - x0) * t, F.top - .5
        F.box("#e6e2d6", c - .55, c + .55, z, z + 1.0, -(y - .55), y + .55, "FKLR", always=True)
        F.cyl("#2f86d8", c, y, z + 1.0, z + 1.6, .62, .62, 8, always=True, turn=math.pi / 8)
        F.cyl("#2f86d8", c, y, z + 1.6, z + 3.1, .8, 0, 8, always=True, turn=math.pi / 8)
    return f
def w9_main(F, x0, x1, z1, ev, sb):
    F.top = 9.6
    tallwin((.05, .125, .27, .345, .42, .58, .655, .73, .875, .95), 1.3, 1.25, 2.5)(F, x0, x1, z1, ev, sb)
    F.box(B("#93432f"), x0, x1, .9, 1.1, .05, 0, "FTB", always=True)
    F.box(B("#93432f"), x0, x1, 4.9, 5.1, .05, 0, "FTB", always=True)
    for t in (.2, .5, .8):
        gab(t, 3.0, 4.4, K("#a88e5c"), C("#7a4a38"), "#e6e2d6", win=(1.2, 1.6, True), back=3.6, band=(.1,))(F, x0, x1, z1, ev, sb)
    turret(.35, 3.7)(F, x0, x1, z1, ev, sb)
h(SCHOOL, "SCHOOL, main range: one tall storey, yellow-brown and red brick, pointed gables, tall arched white windows, tiled roof, small bright BLUE ventilator turret", ring=[(1307.3, 1374.0), (1332.3, 1397.1), _in((1332.3, 1397.1), 7.3), _in((1307.3, 1374.0), 7.3)], src=SCHOOL, y=_ym, wallline=((1307.3, 1374.0), (1332.3, 1397.1)),
  wall=K("#a88e5c"), eaves=6.0, ridge=9.6, roof=C("#7a4a38"), up=[], gf=[], extra=w9_main)
def w9_wing(F, x0, x1, z1, ev, sb):
    tallwin((.25, .5, .75), 1.3, 1.25, 2.6)(F, x0, x1, z1, ev, sb)
    F.box(B("#93432f"), x0, x1, .9, 1.1, .05, 0, "FTB", always=True)
h(SCHOOL, "school, gabled wing towards Byron Road, seen only from afar", "part", ring=[(1303.9, 1364.7), (1310.1, 1370.2), (1293.3, 1389.0), (1287.0, 1383.5)], src=SCHOOL, y=_ym, wallline=((1303.9, 1364.7), (1310.1, 1370.2)), wall=K("#a88e5c"), kind="y", eaves=5.8, ridge=9.7, roof=C("#7a4a38"), depth=24, up=[], gf=[], extra=w9_wing)
h(SCHOOL, "rear parts of the school: plain low blocks with a flat roof", "unseen", ring=[_in((1307.3, 1374.0), 7.3), _in((1332.3, 1397.1), 7.3), (1307.5, 1419.3), (1298.4, 1415.0), (1284.2, 1403.8), (1274.0, 1397.7), (1284.7, 1384.7), (1293.3, 1389.0)],
  src=SCHOOL, y=_ym, wallline=(_in((1307.3, 1374.0), 7.3), _in((1332.3, 1397.1), 7.3)), wall=K("#a88e5c"), kind="flat", eaves=4.4, depth=40, up=[], gf=[])
h((1335.8, 1362.0), "small building inside the school railings: plain modern yellow brick, one storey, low gable", "part", wall=K("#c4aa66"), kind="x", st=1, eaves=2.9, ridge=4.4, roof=C("#6b4a3a"), up=[], gf=[("win", .25, "c3", {"z": 1.0, "h": 1.2}), ("win", .7, "c3", {"z": 1.0, "h": 1.2})])


# ---------------------------------------------------------------- things that are not houses
def props(g):
    if g == "e2":
        gwall(pt(675.6, 7.0, "E"), pt(681.4, 7.2, "E"), 2.1, B(BROWN), "#a08a68")
        for s in (678.4,):            # timber gates
            F = on(s, "E", 6.95, 2.4)
            F.box(W("#7a5c40"), 0, F.W, -.1, 2.0, .06, 0, "FLRT", always=True)
        railgate(681.6, 686.8, "E", 7.3, 1.9)
        gwall(pt(694.7, 8.0, "E"), pt(700.6, 7.6, "E"), 1.8, B(BROWN), "#a08a68")
        railgate(700.8, 706.2, "E", 7.5, 1.9)
        w = [pt(706.4, 7.4, "E"), pt(712, 7.4, "E"), pt(716, 7.6, "E"), pt(718.6, 8.6, "E"), (round(_P[0][0], 2), round(_P[0][1], 2))]
        for a, b in zip(w, w[1:]):
            gwall(a, b, 3.4, K("#96814f"), "#8a7a55", .3)
    elif g == "e3":
        # low wall and black railings at the back of the pavement, round the corner in front of the flats
        for a, b in zip(FLATS, FLATS[1:]):
            gwall(a, b, .35, K("#b09a6c"), rail=.85)
    elif g == "e4":
        w = [pt(844.2, 7.4, "E"), pt(847.0, 7.5, "E")]
        gwall(*w, 1.75, B("#75604c"), "#8a7a68")
        F = T.Frame(w[0], w[1], pt(846, 12, "E"), ter(*w[0]))
        F.box(W("#8a6a4a"), 0, F.W, 1.8, 2.7, 0, .06, "FKLRT", always=True)
        for i in range(3):
            shrub(830.4 + i * 1.1, "E", 6.7, .5)
    elif g == "e6":
        F = T.Frame(_r[1], _r[0], (1268, 1143), ter(*_r[1]))
        if not T.FAR:
            up = [i for i in range(int(F.W / .16)) if clear(F.game(.16 * i, -.8, 0)[::2]) > .4]      # not out on Adelaide Road
            x0, x1 = .16 * up[0], .16 * up[-1] + .09
            for i in up:
                F.box("#e6e2d6", .16 * i, .16 * i + .09, 0, .85, .8, -.77, "FKLRT")
            F.box("#e6e2d6", x0, x1, .3, .37, .77, -.73, "FKTB")
            T.solid_box(F, x0, x1, .8, -.77, .85)
    elif g == "w2":
        bollards("W", [701 + 2.6 * i for i in range(12)], 5.0 + 1.2)
        F = T.Frame(pt(698.4, 9.4, "W"), pt(698.4, 13.0, "W"), pt(702, 11, "W"), ter(*pt(698.4, 9, "W")))
        F.f("#2f5a42", [(0, -1.1, 2.35), (F.W, -1.1, 2.35), (F.W, 0, 2.85), (0, 0, 2.85)])
        F.f("#2f5a42", [(F.W, -1.1, 2.33), (0, -1.1, 2.33), (0, 0, 2.83), (F.W, 0, 2.83)])
    elif g == "w3":
        for i in range(3):
            F = T.Frame((1131.5 + i * 1.3, 1018.2 + i * .9), (1132.3 + i * 1.3, 1018.8 + i * .9), (1127, 1024), ter(1132, 1018))
            ball(F, .4, .3, .55, .55, "#4a6b35", 7, 4)
        # black iron gates before the flats
        a, b = (1169.2, 1052.2), (1170.2, 1062.6)
        gwall(a, b, .3, B(BROWN), rail=1.5)
    elif g == "w5":
        F = on(932.2, "W", 11.5, 1.0)
        ball(F, .5, 0, 1.1, 1.4, "#4a6b35", 8, 5)
    elif g == "w9":
        gwall(pt(1163.4, 8.2, "W"), pt(1165.3, 7.8, "W"), .45, B(BROWN), "#8d8878", rail=1.9)
        gwall(pt(1165.3, 7.8, "W"), pt(1175.8, 7.8, "W"), .45, B(BROWN), "#8d8878", rail=1.9)
        gwall(pt(1175.8, 7.8, "W"), pt(1186, 7.8, "W"), .45, B(BROWN), "#8d8878", rail=1.9)
        gwall(pt(1186, 7.8, "W"), pt(1194, 7.8, "W"), .45, B(BROWN), "#8d8878", rail=1.9)
        for i in range(4):
            F = on(1177.4 + i * 2.6, "W", 8.05, 1.5)
            F.box("#2f69bd" if i % 2 else "#3f7fd0", 0, F.W, .6, 1.8, 0, .04, "FK", always=True)
        for s in (1163, 1188.5, 1191.5):
            shrub(s, "W", 9.6, .8)
        shelter(1187, "W", 6.1, "#6b2430")
        # cream shade sails over the playground
        for x, z in ((1322, 1371), (1329, 1377)):
            y = ter(x, z)
            p = [T.wpt(x - 3, z - 2, y + 3.2), T.wpt(x + 2.4, z - 2.6, y + 2.6), T.wpt(x + 3, z + 2.4, y + 3.3)]
            T.face("#e6dcc0", p)
            T.face("#e6dcc0", p[::-1])
            for q in ((x - 3, z - 2), (x + 2.4, z - 2.6), (x + 3, z + 2.4)):
                F = T.Frame(q, (q[0] + 1, q[1]), (q[0], q[1] + 1), ter(*q))
                F.cyl("#8d9194", 0, 0, -.3, 3.3, .05, n=5)


# the line of the railings in front of the flats: from the side street round the junction to the first shop
FLATS = [(1171.3, 967.4), (1163.6, 975.9), (1156.6, 984.2), (1155.0, 987.6), (1156.0, 992.5), (1159.7, 1001.0)]


def railgate(s0, s1, side, off, ht):
    """Metal gates between two short posts."""
    F = on((s0 + s1) / 2, side, off, s1 - s0)
    for x in (0, F.W / 2 - .05, F.W - .1):
        F.box("#24272a", x, x + .1, -.4, ht + .1, .05, .05, "FKLRT", always=True)
    for z in (.15, ht - .15):
        F.box("#24272a", 0, F.W, z, z + .05, .02, .02, "FKTB", always=True)
    if not T.FAR:
        for i in range(int(F.W / .14)):
            F.rect("#24272a", .14 * i, .14 * i + .03, .1, ht, 0)
            F.f("#24272a", [(.14 * i + .03, .005, .1), (.14 * i, .005, .1), (.14 * i, .005, ht), (.14 * i + .03, .005, ht)])
    WALLS.append([pt(s0, off, side), pt(s1, off, side), min(ter(*pt(s0, off, side)), ter(*pt(s1, off, side))) - .5, max(ter(*pt(s0, off, side)), ter(*pt(s1, off, side))) + ht])


# ---------------------------------------------------------------- footways and paved forecourts
# half widths of the carriageways as scripts/tile_builder.gd draws them
HALF = {"tertiary": 4.25, "residential": 3.25, "service": 2.0, "unclassified": 3.25}
ROADS = [(r, HALF[t["highway"]]) for t, r in WAYS if t["highway"] in HALF]


_CG = {}


def clear(q):
    """Distance to the edge of the nearest carriageway; negative on it."""
    best = 1e9
    k = (q[0] // 20, q[1] // 20)
    if k not in _CG:
        c = (k[0] * 20 + 10, k[1] * 20 + 10)
        _CG[k] = [(w, a, b) for r, w in ROADS for a, b in zip(r, r[1:]) if math.dist(mix(a, b, .5), c) < math.dist(a, b) / 2 + 35]
    if 1:
        for w, a, b in _CG[k]:
            dx, dz = b[0] - a[0], b[1] - a[1]
            t = max(0, min(1, ((q[0] - a[0]) * dx + (q[1] - a[1]) * dz) / ((dx * dx + dz * dz) or 1e-9)))
            best = min(best, math.hypot(q[0] - a[0] - dx * t, q[1] - a[1] - dz * t) - w)
    return best


WALK, YARD, REDBROWN = (P + "asphalt", "#958e83"), (P + "asphalt", "#8f8a80"), (P + "asphalt", "#94705f")
LIFT = .13
# whole footways where the map gives the street none: side, from s, to s
FOOT = [("E", 857, 941), ("E", 946, 1058), ("E", 1064, 1131), ("W", 788, 840), ("W", 844.5, 1001), ("W", 1006, 1033), ("W", 1037.5, 1084), ("W", 1088.5, 1155)]
# ground between the game's own pavement (it ends about 6.4 m out) and the house fronts: side, from, to, inner edge, how far to look
PAVED = [("W", 602, 631, 6.3, 12), ("W", 636.5, 691, 6.3, 12), ("W", 696, 745, 6.3, 12), ("E", 588.5, 606, 5.6, 8), ("E", 619, 628, 5.6, 8), ("E", 640, 652.5, 5.0, 9), ("E", 667, 676, 6.3, 9), ("E", 686, 695, 6.3, 10),
         ("E", 804, 846, 5.6, 12)]


def top(q):
    """The highest drawn ground within half a metre, so that no grass stands through between the stations."""
    return max(ter(q[0] + x, q[1] + z) for x, z in ((0, 0), (.45, 0), (-.45, 0), (0, .45), (0, -.45))) + LIFT


def quad(col, a, b, c, d, dy=0.0):
    f = [T.wpt(*q, top(q) + dy) for q in (a, b, c, d)]
    up = (f[2][0] - f[0][0]) * (f[3][1] - f[1][1]) - (f[2][1] - f[0][1]) * (f[3][0] - f[1][0]) > 0
    T.face(col, f if up else f[::-1])


def skirt(a, b, out):
    """The edge of a slab, 0.3 m down, seen from the side `out` lies on."""
    f = [T.wpt(*a, top(a) - .3), T.wpt(*b, top(b) - .3), T.wpt(*b, top(b)), T.wpt(*a, top(a))]
    n = (f[1][1] - f[0][1], -(f[1][0] - f[0][0]))
    o = T.wpt(*out, 0)
    T.face("#97948a", f if n[0] * (o[0] - f[0][0]) + n[1] * (o[1] - f[0][1]) > 0 else f[::-1])


def strip(A, B_, col, step=1.4, dy=0.0):
    """Paving between two lines with the same number of points (ruled, cut into squares of about 1.4 m)."""
    for a, b, c, d in zip(A, A[1:], B_, B_[1:]):
        n = max(1, math.ceil(max(math.dist(a, b), math.dist(c, d)) / step))
        m = max(1, math.ceil(max(math.dist(a, c), math.dist(b, d)) / step))
        g = lambda i, j: mix(mix(a, b, i / n), mix(c, d, i / n), j / m)
        for i in range(n):
            for j in range(m):
                quad(col, g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1), dy)
            skirt(g(i, 0), g(i + 1, 0), mix(g(i, 0), g(i, 1), -1))


def footway():
    gone = {tuple(i["p0"]) for i in INFO}
    rings = [i["ring"] for i in INFO] + [b[2] for b in BLD if b[0] not in gone]
    global inside
    boxes, plain = {id(r): (min(p[0] for p in r), max(p[0] for p in r), min(p[1] for p in r), max(p[1] for p in r)) for r in rings}, inside

    def inside(q, r):
        x = boxes.get(id(r))
        return (x is None or (x[0] <= q[0] <= x[1] and x[2] <= q[1] <= x[3])) and plain(q, r)

    for side, s0, s1, *more in [(*f, 4.27, 12.5) for f in FOOT] + PAVED:
        inner, look = more
        whole = inner < 4.5
        n = max(1, round((s1 - s0) / 1.25))
        st = []
        for i in range(n + 1):
            s, d, hit = s0 + (s1 - s0) * i / n, inner + .1, None
            while d < look:
                q = pt(s, d, side)
                if d > 5 and clear(q) < .05:
                    break
                if any(inside(q, r) for r in rings):
                    hit = d + .12
                    break
                d += .1
            st.append([s, hit, min(d, 6.4)])
        for i, a in enumerate(st):              # a gap between two houses is paved as far as they are
            if a[1] is None:
                l = next((st[j][1] for j in range(i - 1, max(-1, i - 5), -1) if st[j][1]), None)
                r = next((st[j][1] for j in range(i + 1, min(n + 1, i + 5)) if st[j][1]), None)
                if l and r and a[2] >= 6.39:
                    a[2] = min(l, r)
        for a, b in zip(st, st[1:]):
            oa, ob = a[1] or a[2], b[1] or b[2]
            if abs(oa - ob) > 2.5:
                oa = ob = min(oa, ob)
            if not whole and min(oa, ob) < inner + .15:
                continue
            m = max(1, math.ceil((max(oa, ob) - 6.4) / 1.4)) if max(oa, ob) > 6.6 else 0
            w = lambda o: ([4.27, 4.42, 5.0, 5.7, min(6.4, o)] if o > 5.8 else [4.27, 4.42, 4.42 + (o - 4.42) / 3, 4.42 + (o - 4.42) * 2 / 3, o]) if whole else [inner, max(inner + .05, min(6.4, o))]
            da, db = ([*w(o), *[max(6.4, inner) + (o - max(6.4, inner)) * (j + 1) / m if o > 6.4 else o for j in range(m)]] for o in (oa, ob))
            A, B_ = [pt(a[0], d, side) for d in da], [pt(b[0], d, side) for d in db]
            for j in range(len(A) - 1):
                if math.dist(A[j], A[j + 1]) + math.dist(B_[j], B_[j + 1]) > .02:
                    quad("#97948a" if j == 0 and whole else (WALK if j < 4 else YARD), A[j], A[j + 1], B_[j + 1], B_[j], 0 if whole else -.04)
            skirt(A[0], B_[0], pt(a[0], 0, side))
    # round the corners: from the side walls of the corner houses out to the side street
    for i in INFO:
        r = [tuple(q) for q in i["ring"]]
        for a, b in zip(r, r[1:] + r[:1]):
            L = math.dist(a, b)
            if L < 1.0 or i["group"] == "w9" or "flats" in i["look"] or i["s"] > 1130 and i["side"] == "E":
                continue
            o = (-(b[1] - a[1]) / L, (b[0] - a[0]) / L)
            m = mix(a, b, .5)
            if inside((m[0] + o[0] * .1, m[1] + o[1] * .1), r):
                o = (-o[0], -o[1])
            c = near(m)
            if (o[0] * (c[1][0] - m[0]) + o[1] * (c[1][1] - m[1])) / c[0] > .8:
                continue                       # the street front has its footway already
            k = max(1, round(L / 1.25))
            rows = []
            for j in range(k + 1):
                p, d, ok = mix(a, b, j / k), .1, False
                while d < 5.5:
                    q = (p[0] + o[0] * d, p[1] + o[1] * d)
                    if clear(q) < .04:
                        ok = True
                        break
                    if any(inside(q, v) for v in rings):
                        break
                    d += .1
                rows.append((p, d - .1 if ok else 0))
            for (p, d), (q, e) in zip(rows, rows[1:]):
                if min(d, e) < .3:
                    continue
                g = lambda v, w: (v[0] + o[0] * w, v[1] + o[1] * w)
                h_ = max(1, math.ceil(max(d, e) / 1.3))
                for t in range(h_):
                    quad(WALK, g(p, d * t / h_), g(q, e * t / h_), g(q, e * (t + 1) / h_), g(p, d * (t + 1) / h_), -.015)
                skirt(g(p, d), g(q, e), g(p, d + 2))
    # the wide red-brown paving in front of the shops by the junction (survey s 759 E)
    lay = [(1160.0, 1000.6), (1162.0, 1005.0), (1164.7, 1011.0), (1167.4, 1017.0)]      # the lay-by's east kerb
    fr = [(1161.25, 1002.3), (1163.1, 1006.4), (1164.88, 1010.2), (1168.4, 1018.0)]
    LAYBY = next(r for r, w in ROADS if w == 2.0 and any(1150 < q[0] < 1175 and 995 < q[1] < 1025 for q in r))
    kerb = lambda q, sd: _off(LAYBY, q, sd * 2.04)
    A, B_ = [], []
    for q in fr:
        A.append(kerb(q, 1))
        B_.append(q)
    strip(A, B_, REDBROWN)
    A2 = [A[-1], pt(789.5, 4.3, "E"), pt(797, 4.3, "E"), pt(804, 4.3, "E")]
    strip(A2, [fr[-1], (1169.1, 1019.5), (1171.2, 1024.2), (1173.4, 1028.95)], REDBROWN)
    # from the crossing round to the lay-by, in front of the railings; then the island between lay-by and street
    strip([pt(s, 4.3, "E") for s in (747.5, 752, 757)], [mix(FLATS[2], FLATS[3], .6), FLATS[3], FLATS[4]], REDBROWN)
    strip([pt(757, 4.3, "E"), pt(761, 4.3, "E")], [FLATS[4], FLATS[5]], REDBROWN)
    isl = [762, 766, 770, 773.5]
    strip([pt(s, 4.3, "E") for s in isl], [kerb(pt(s, 6.5, "E"), -1) for s in isl], REDBROWN)


def _off(line, q, d):
    """The point beside q on a line `d` metres to the east (or, negative, west) of a road's middle."""
    best = None
    for a, b in zip(line, line[1:]):
        L = math.dist(a, b) or 1e-9
        u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        t = max(0, min(L, (q[0] - a[0]) * u[0] + (q[1] - a[1]) * u[1]))
        c = (a[0] + u[0] * t, a[1] + u[1] * t)
        if best is None or math.dist(c, q) < best[0]:
            n = (u[1], -u[0]) if u[1] > 0 else (-u[1], u[0])
            best = (math.dist(c, q), (c[0] + n[0] * d, c[1] + n[1] * d))
    return best[1]


def main():
    global CUR
    groups = []
    for r in ROWS:
        if r[0] not in groups:
            groups.append(r[0])
    data = {}
    for g in groups:
        rows = [r for r in ROWS if r[0] == g]
        pts = [q for r in rows for q in (r[6] or find(r[1], r[4])[2])]
        o = (round(sum(p[0] for p in pts) / len(pts)), round(sum(p[1] for p in pts) / len(pts)))
        for far in (False, True):
            T.FAR = far
            T.reset(o)
            WALLS.clear()
            infos = []
            for r in rows:
                CUR = r[6] or find(r[1], r[4])[2]
                infos.append(build_row(r))
            t0 = T.tris()
            props(g)
            pt_ = T.tris() - t0
            n, surf = T.write(os.path.join(OUT, "%s_%s%s.glb" % (NAME, g, "_far" if far else "")), g)
            print("%s%s: %d buildings, %d triangles, %d surfaces, props %d" % (g, " far" if far else "", len(infos), n, surf, pt_))
            if not far:
                INFO.extend(infos)
                data[g] = {"origin": o, "signs": [list(s) for s in T.SIGNS], "walls": [[*map(lambda v: round(v, 2), (*a, *b)), round(lo, 2), round(hi, 2)] for a, b, lo, hi in WALLS], "fences": [list(w) for w in T.FENCES], "near": n, "far": 0, "props": pt_, "surf": surf}
            else:
                data[g]["far"] = n
                for a, b in zip(INFO[-len(infos):], infos):
                    a["far"] = b["tris"]
    T.FAR = False
    fo = (1230, 1140)
    T.reset(fo)
    footway()
    n, surf = T.write(os.path.join(OUT, NAME + "_foot.glb"), "foot")
    print("footways: %d triangles" % n)
    data["foot"] = {"origin": fo, "near": n}
    json.dump({"groups": data, "houses": INFO}, open(os.path.join(HERE, NAME + ".json"), "w", newline="\n"), indent=0)
    write_gd(data)
    print("%d buildings: %d seen, %d part, %d unseen; %d on assumed outlines; largest %s" % (len(INFO), *[sum(i["seen"] == k for i in INFO) for k in ("seen", "part", "unseen")], sum(not i["mapped"] for i in INFO), sorted([(i["tris"], i["look"][:40]) for i in INFO])[-4:]))


def write_gd(data):
    """scripts/lm_sv_canterbury_mid.gd = lm_sv_canterbury_mid.src.gd plus the tables."""
    j = lambda v: json.dumps(v, ensure_ascii=False)
    out = ["## First points of the mapped outlines these models replace.", "const SKIP: Array[Vector2] = ["]
    done = set()
    for i in INFO:
        if i["mapped"] and tuple(i["p0"]) not in done:
            done.add(tuple(i["p0"]))
            out.append("\tVector2(%s, %s),    # s %d %s" % (*i["p0"], i["s"], i["side"]))
    out += ["]", "", "# Written by tools/blender/lm_sv_canterbury_mid.py: origin, tile, lettering, outlines and walls for collision.", "const DATA := {"]
    for g, d in data.items():
        o = d["origin"]
        out.append('\t"%s": {"origin": Vector2(%s, %s), "tile": "%d_%d",' % (g, o[0], o[1], o[0] // 1000, o[1] // 1000))
        for k, rows in (("signs", d.get("signs", [])),
                        ("rings", [[round(min(i["y"] - 1.6, i["base"]), 2), i["top"], *[c for q in i["ring"] for c in (round(q[0], 2), round(q[1], 2))]] for i in INFO if i["group"] == g]),
                        ("walls", [[w[4], w[5], *w[:4]] for w in d.get("walls", [])] + d.get("fences", []))):
            if rows:
                out.append('\t\t"%s": [' % k)
                out += ["\t\t\t%s," % j(r) for r in rows]
                out.append("\t\t],")
        out.append("\t},")
    out.append("}")
    src = open(os.path.join(HERE, NAME + ".src.gd"), encoding="utf-8").read()
    with open(os.path.join(ROOT, "scripts", NAME + ".gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write(src + "\n".join(out) + "\n")


if __name__ == "__main__":
    main()
