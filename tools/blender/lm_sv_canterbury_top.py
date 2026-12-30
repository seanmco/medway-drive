# Canterbury Street, Gillingham, s 1180 to the A2 (metres up from the High Street): one row for every mapped house.
#   python -I lm_sv_canterbury_top.py      (in tools/blender: writes ../../assets/models/lm_sv_canterbury_top_*.glb
#                                           and lm_sv_canterbury_top.json, from which the .gd tables are made)
# Reads only this project's data (outlines, ground heights). What each house looks like comes from the written survey.
# seen: "seen" = described in the survey, "part" = only at a picture's edge, "unseen" = plain guess true to the outline.
# In the upper part the map draws the road up to 4 m too far east, over the front of the terrace from s 1540 to 1630:
# those outlines are cut back (see KEEP), their backs and party walls stay where they are mapped.
import gzip, json, math, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lm_sv_canterbury_top_types as T
from lm_sv_canterbury_top_types import R, B, K, S, C, W, Q, G, P
ROOT = os.path.join(HERE, "..", "..")
OUT = os.path.join(ROOT, "assets", "models")
NAME = "lm_sv_canterbury_top"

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


_T = {}


def ground(x, z):
    """The ground as the game draws it: fitted to the roads, up to 0.25 m off the survey (lm_sv_canterbury_top_ground.gd writes it)."""
    if not _T:
        for t in json.load(open(os.path.join(HERE, "lm_sv_canterbury_top_ground.json"))):
            for i in range(math.floor(min(t[0::3]) / 4), math.floor(max(t[0::3]) / 4) + 1):
                for j in range(math.floor(min(t[1::3]) / 4), math.floor(max(t[1::3]) / 4) + 1):
                    _T.setdefault((i, j), []).append(t)
    best = None
    for ax, az, ay, bx, bz, by, cx, cz, cy in _T.get((math.floor(x / 4), math.floor(z / 4)), ()):
        d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        u, v = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d, ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d
        if u > -1e-4 and v > -1e-4 and u + v < 1.0001:
            h = u * ay + v * by + (1 - u - v) * cy
            best = h if best is None else max(best, h)
    return ter(x, z) if best is None else best


def area(r):
    return sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) / 2


# half widths of the carriageways as scripts/tile_builder.gd draws them
WID = {"primary": 11.0, "tertiary": 8.5, "residential": 6.5, "service": 4.0}
BLD, ROAD, WAYS = [], [], []
for f in json.load(open(os.path.join(ROOT, "data/tiles/t_1_1.json"))):
    p, t = f.get("p"), f.get("t", {})
    if not p:
        continue
    r = [(p[i] / 10, p[i + 1] / 10) for i in range(0, len(p), 2)]
    if not any(1320 < q[0] < 1680 and 1300 < q[1] < 1880 for q in r):
        continue
    if "building" in t:
        BLD.append((r[0], abs(area(r[:-1])), r[:-1], t))
    elif t.get("highway") in WID:
        w = WID[t["highway"]]
        if t["highway"] == "primary" and int(t.get("lanes", 0)):
            w = max(w * 0.7, int(t["lanes"]) * 3.4 + 1.0)
        ROAD.append((r, w / 2))
        if t.get("name") == "Canterbury Street":
            WAYS.append(r)


def _way(a, b):
    return next(r for r in WAYS if math.dist(r[0], a) < .2 and math.dist(r[-1], b) < .2)


CL = _way((1475.9, 1513.8), (1262.0, 1203.5))[::-1] + _way((1504.3, 1555.1), (1576.5, 1768.4)) + _way((1576.5, 1768.4), (1603.7, 1802.4))[1:] + _way((1603.7, 1802.4), (1625.0, 1837.9))[1:]
SS = [988.16]
for a, b in zip(CL, CL[1:]):
    SS.append(SS[-1] + math.dist(a, b))


def seg(q, a, b):
    L = math.dist(a, b)
    t = max(0, min(1, ((q[0] - a[0]) * (b[0] - a[0]) + (q[1] - a[1]) * (b[1] - a[1])) / L / L)) if L else 0
    c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    return math.dist(q, c), c, L * t


def near(q):
    best = (1e9,)
    for i, (a, b) in enumerate(zip(CL, CL[1:])):
        d, c, l = seg(q, a, b)
        if d < best[0]:
            best = (d, c, SS[i] + l)
    return best


def clear(q):
    """Metres from the edge of the nearest carriageway (negative: on it)."""
    return min(seg(q, a, b)[0] - w for r, w in ROAD for a, b in zip(r, r[1:]))


def at(s):
    i = max(i for i in range(len(CL) - 1) if SS[i] <= s)
    L, a, b = SS[i + 1] - SS[i], CL[i], CL[i + 1]
    t = (s - SS[i]) / L
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), ((b[0] - a[0]) / L, (b[1] - a[1]) / L)


def pt(s, off, side):
    p, u = at(s)
    n = (u[1], -u[0]) if side == "E" else (-u[1], u[0])
    return (p[0] + n[0] * off, p[1] + n[1] * off)


def kerb(s, side):
    """How far the carriageway edge is from the centre line on this side."""
    d = 2.0
    while clear(pt(s, d, side)) < 0 and d < 12:
        d += .05
    return d


def _n(x, z):
    L = math.hypot(x, z)
    return (x / L, z / L)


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


# ---------------------------------------------------------------- rows


def halfplane(ring, p, n):
    """The part of an outline on the side of p that n points to."""
    out = []
    f = lambda q: (q[0] - p[0]) * n[0] + (q[1] - p[1]) * n[1]
    for i in range(len(ring)):
        a, b = ring[i], ring[(i + 1) % len(ring)]
        u, v = f(a), f(b)
        if u >= 0:
            out.append(a)
        if (u >= 0) != (v >= 0):
            t = u / (u - v)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return [q for i, q in enumerate(out) if math.dist(q, out[i - 1]) > .02]


KEEP = 1.9        # (also given to a house whose wall leaves less than NARROW)
NARROW = 1.6
# metres of footway kept clear in front of a house whose outline comes on to the road


# ---------------------------------------------------------------- rows
ROWS, INFO, WALLS = [], [], []


def h(p0, look, seen="seen", m2=None, toward=None, cut=None, sub=0, custom=None, noclip=False, side_s=None, ylow=False, trim=None, **k):
    ROWS.append((GROUP, p0, look, seen, m2, toward, cut, sub, custom, noclip, side_s, trim, k))


def build_row(row):
    g, p0, look, seen, m2, toward, cut, sub, custom, noclip, side_s, trim, k = row
    k = dict(k)
    b = find(p0, m2)
    ring, t = b[2], b[3]
    if cut:
        for s, sg in ((cut[0], 1), (cut[1], -1)):
            p, _ = at(max(s, SS[0] + .1))
            _, u = at((max(cut[0], 1155) + cut[1]) / 2)
            ring = halfplane(ring, p, (u[0] * sg, u[1] * sg))
    if trim:
        ring = halfplane(ring, *trim)
    d, a, c = front(ring, toward) or (0, ring[1], ring[2])
    moved = 0.0
    low = min(clear(a), clear(c), clear(((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)))
    if low < NARROW and not noclip and not custom:
        moved = round(KEEP - low, 2)
        L = math.dist(a, c)
        n = ((c[1] - a[1]) / L, -(c[0] - a[0]) / L)
        q = near(a)[1]
        if n[0] * (q[0] - a[0]) + n[1] * (q[1] - a[1]) > 0:
            n = (-n[0], -n[1])
        ring = halfplane(ring, (a[0] + n[0] * moved, a[1] + n[1] * moved), n)
        d, a, c = front(ring, toward)
    mid = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
    q = near(mid)
    n = ((q[1][0] - mid[0]) / q[0], (q[1][1] - mid[1]) / q[0]) if not toward else toward
    gap = clear(mid) - 2.0                      # free ground between a 2 m footway and the wall
    hr, hw, gg = float(t.get("_hr", 78)) / 10, float(t.get("_hw", 55)) / 10, float(t.get("_g", 0)) / 10
    y = max(ground(e[0] + n[0] * 0.4, e[1] + n[1] * 0.4) for e in (a, c)) + 0.12
    feet = [ground(*q) for q in ring] + [ground((q[0] + v[0]) / 2, (q[1] + v[1]) / 2) for q, v in zip(ring, ring[1:] + ring[:1])]
    T.BASE = min(-0.9, min(feet) - y - 0.25)
    t0 = T.tris()
    if custom:
        T.REAR = None
        top = custom(ring, y)
    else:
        if "eaves" not in k:
            k["eaves"] = min(6.0, max(5.3, hw))
        if "ridge" not in k:
            k["ridge"] = max(k["eaves"] + 1.9, min(k["eaves"] + 3.2, (gg + hr - y) if gg else hr))
        if ("gf" in k and any(i[0] in ("cant", "square") for i in k["gf"]) or k.get("garden")) and "sb" not in k:
            k["sb"] = 0.0 if gap > 0.3 else 0.55
        if k.get("garden"):
            if gap < .9:
                k["garden"] = (-0.02, *k["garden"]) if k["sb"] else (max(.6, gap + .5), *k["garden"])
            else:
                k["garden"] = (min(gap, 4.0), *k["garden"])
        T.house(ring, (a, c), y, **k)
        top = y + (k["ridge"] if k.get("kind") != "flat" else k["eaves"] + k.get("parapet", 0.0))
    s = side_s or q[2]
    sd = "E" if (mid[0] - q[1][0]) * at(q[2])[1][1] - (mid[1] - q[1][1]) * at(q[2])[1][0] > 0 else "W"
    return {"p0": p0, "sub": sub, "m2": round(b[1]), "s": round(s, 1), "side": sd, "look": look, "seen": seen, "ring": ring, "moved": moved, "clear": round(clear(mid), 2),
            "y": round(y, 2), "base": round(y + T.BASE, 2), "g": round(y - .12, 2), "top": round(top, 2), "tris": T.tris() - t0, "group": g, "mid": [round(mid[0], 1), round(mid[1], 1)], "w": round(math.dist(a, c), 1)}


# ---------------------------------------------------------------- free-standing walls
def gwall(a, b, ht, mat, cap="#b8b2a4", th=.22, step=4.0, lift=0.0, piers=None):
    """A free-standing wall between two game points, stepping with the ground."""
    L = math.dist(a, b)
    n = max(1, int(L / step + .5))
    u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    for i in range(n):
        p, q = (a[0] + u[0] * L * i / n, a[1] + u[1] * L * i / n), (a[0] + u[0] * L * (i + 1) / n, a[1] + u[1] * L * (i + 1) / n)
        y0 = (ground(*p) + ground(*q)) / 2 + lift
        F = T.Frame(p, q, (p[0] - u[1] * 5, p[1] + u[0] * 5), y0)
        F.box(mat, 0, F.W, -.8, ht, 0, th, "FKLR", always=True)
        F.box(cap, -.03, F.W + .03, ht, ht + .08, .04, th + .04, "FKLRTB", always=True)
        if piers:
            F.box(piers, -.02, .45, -.8, ht + .2, .09, th + .09, "FKLRT", always=True)
    WALLS.append([a, b, min(ground(*a), ground(*b)) - .5, max(ground(*a), ground(*b)) + ht])


def ball(F, x, y, z, r, col):
    n, m = 9, 6
    p = lambda i, j: (x + r * math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n), y + r * math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n), z + r * .92 * math.cos(math.pi * j / m))
    for i in range(n):
        for j in range(m):
            f = [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i + 1, j)]
            f = f[:3] if j == m - 1 else ([f[0], f[1], f[2]] if j == 0 else f)
            F.f(col, f)


def inside(q, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


RO, DRED, WHITE, CREAM = "#a5553c", "#6e2b29", "#eeeeea", "#e8dfc6"
SEEN, PART, UNSEEN = "seen", "part", "unseen"


# ---------------------------------------------------------------- repeated types
def gable(t=.34, half=1.45, hgt=2.1, col=None, barge="#ecebe4", pat=None, d=.55, z0=5.16, roof=None, more=None, teeth=None):
    """A steep front gable over a bay, its roof running back into the main one; pat: colour of timbers on it."""
    def f(F, x0, x1, z1, ev, sb):
        c, y, r = x0 + (x1 - x0) * t, sb - d - .03, roof or S()
        e, tp = half + .14, z0 + hgt
        F.f(col or R(CREAM), [(c - half, y, z0), (c + half, y, z0), (c, y, tp)])
        lo = z0 - .14 * hgt / half
        F.f(r, [(c - e, y - .18, lo), (c, y - .18, tp + .06), (c, 4.2 + sb, tp + .06), (c - e, 4.2 + sb, lo)][::-1])
        F.f(r, [(c + e, y - .18, lo), (c + e, 4.2 + sb, lo), (c, 4.2 + sb, tp + .06), (c, y - .18, tp + .06)][::-1])
        for s in (-1, 1):
            F.beam(barge, (c + s * e, y - .16, lo + .02), (c, y - .16, tp), .17, .06, always=True)
            for i in range(8) if teeth and not T.FAR else ():        # toothed or scalloped lower edge of the barge boards
                p = lambda v, dz=0: (c + s * e * (1 - v), y - .2, lo + (tp - lo) * v - .07 + dz)
                a, b, m = p(i / 8), p((i + 1) / 8), p((i + .5) / 8, -.17)
                f_ = [a, m, b] if teeth == "tooth" else [a, p((i + .2) / 8, -.13), m, p((i + .8) / 8, -.13), b]
                F.f(barge, f_ if s < 0 else f_[::-1])
        if pat:
            for q in (-.5, 0, .5):
                F.rect(pat, c + q * half - .05, c + q * half + .05, z0, z0 + hgt * (1 - abs(q)) - .1, y - .02)
            F.rect(pat, c - half, c + half, z0, z0 + .12, y - .025)
        if more:
            more(F, x0, x1, z1, ev, sb)
    return f


def ed(p0, look, wall, bayc=None, door="#1f2022", flip=False, kind="cant", g=None, barge="#ecebe4", pat=None, trim="#dedbd0", hood=None, seen=SEEN, w=2.6, teeth=None, more=None, **k):
    """Edwardian house: a two-storey bay (under a gable g, or a small hipped cap), a door and a window over it."""
    bt, dt = (.66, .18) if flip else (.34, .82)
    o = {"two": True, "wall": bayc or wall, "trim": trim}
    if not g:
        o.update(roof=k.get("roof") or S(), rise=.7)
    dr = {"surround": trim}
    if hood:
        dr["porch"] = hood
    dr.update(k.pop("dopt", {}))
    k.setdefault("stacks", ("R",) if flip else ("L",))
    k.setdefault("garden", (.8, B("#7d5f4b")))
    k.setdefault("eaves", 5.6)
    if g:
        k["extra"] = gable(bt, w / 2 + .1, 2.1, g, barge, pat, roof=k.get("roof"), more=more, teeth=teeth)
    h(p0, look, seen, wall=wall, up=[(dt, "slim")], gf=[(kind, bt, w, o), ("door", dt, door, dr)], head=k.pop("head", trim), **k)


def quoined(dt, col="#1f2022"):
    """Alternate long and short blocks up both sides of a door."""
    def f(F, x0, x1, z1, ev, sb):
        cx = min(max(x0 + (x1 - x0) * dt, x0 + .625), x1 - .625)
        for s in (-1, 1):
            for i in range(8):
                a = cx + s * .66
                b = a + s * (.24 if i % 2 else .1)
                F.box(col, min(a, b), max(a, b), .05 + i * .27, .3 + i * .27, .05 - sb, sb, "FLRT")
    return f


def slab(F, c, hw, hg, cols, ev, ridge, half, y=-.12, z0=-.6, roofc="#565b61", over=.18):
    """A gable to the street in front of a roof of the given ridge and half depth; left and right halves in their own material."""
    back = half * hg / (ridge - ev)
    for s, col in ((-1, cols[0]), (1, cols[1])):
        a, b = sorted((c, c + s * hw))
        F.f(col, [(a, y, z0), (b, y, z0), (b, y, ev if s > 0 else ev + hg), (a, y, ev + hg if s > 0 else ev)])
        F.box(col, c + s * hw - .01, c + s * hw + .01, z0, ev, -y, 0, "LR", always=True)
        q = [(c, y - over, ev + hg + .06), (c, back, ev + hg + .06), (c + s * (hw + .2), 0.02, ev - .08), (c + s * (hw + .2), y - over, ev - .08)]
        F.f(roofc, q[::-1] if s < 0 else q)


def bx(p0, look, wall, box="#ecebe4", door="#5d2f2c", flip=False, roof=None, seen=SEEN, **k):
    """Raised terrace house without a gable: paired sashes with stone heads, a boarded box bay under a small tiled roof."""
    bt, dt = (.66, .18) if flip else (.34, .82)
    k.setdefault("stacks", ("R",) if flip else ("L",))
    k.setdefault("garden", (.95, B("#7d5f4b")))
    h(p0, look, seen, wall=wall, eaves=k.pop("eaves", 5.8), up=[(.5, "2sash")], head=k.pop("head", "#ecebe4"),
      gf=[("square", bt, 2.3, {"wall": W(box), "trim": box, "roof": roof or C("#7a4a38"), "rise": .55, "top": 2.75, "win": (1.1, 1.35)}), ("door", dt, door, {"up": .5})], **k)


def t3(p0, look, wall, bayc=None, door="#1f2022", flip=False, hood=None, seen=SEEN, full=False, **k):
    """Later terrace house: one wide window over a single-storey canted bay under a small slate hood."""
    bt, dt = (.64, .15) if flip else (.36, .85)
    k.setdefault("stacks", ("R",) if flip else ("L",))
    k.setdefault("garden", (.7, B("#7d5f4b")))
    up = k.pop("up", [(.5, "c3")])
    o = {"wall": bayc or wall, "roof": hood or S("#45484d"), "rise": .55, "top": 2.6}
    if full:
        hd = hood or S("#45484d")
        def ex(F, x0, x1, z1, ev, sb):
            F.f(hd, [(x0 + .05, sb - .75, 2.62), (x1 - .05, sb - .75, 2.62), (x1 - .05, sb, 3.15), (x0 + .05, sb, 3.15)])
            F.box("#dedbd0", x0 + .05, x1 - .05, 2.5, 2.62, .72 - sb, sb, "FLRB")
        k["extra"] = ex
        o.update(top=2.45, rise=0, roof="#dedbd0")
    h(p0, look, seen, wall=wall, eaves=k.pop("eaves", 5.4), up=up, gf=[("cant", bt, 2.3, o), ("door", dt, door, k.pop("dopt", {"surround": "#dedbd0"}))], **k)


def porch(col, glass=True, z=2.75):
    """A glazed or boarded porch across the ground floor."""
    def f(F, x0, x1, z1, ev, sb):
        a, b, y = x0 + .1, x1 - .1, sb - .9
        F.box(col, a, b, -.6, .75, -y, sb, "FLRT", always=True)
        n = 5
        for i in range(n + 1):
            x = a + (b - a - .08) * i / n
            F.box(col, x, x + .08, .75, z - .2, -y, y + .08, "FLR")
        F.rect((P + "glass", "#000000"), a, b, .75, z - .2, y + .05)
        for x, r in ((a, 0), (b, 1)):
            F.f((P + "glass", "#000000"), [(x, sb, .75), (x, y, .75), (x, y, z - .2), (x, sb, z - .2)][::-1 if r else 1])
        F.box(col, a - .05, b + .05, z - .2, z, -y + .06, sb, always=True)
        F.f(S("#45484d"), [(a - .1, y - .12, z), (b + .1, y - .12, z), (b + .1, sb, z + .45), (a - .1, sb, z + .45)])
        o = T.Op(b - .75, .85, .1, 2.1)
        F.rect(col, o.x0, o.x1, o.z0, o.z1, y - .02)
    return f


def flatshop(F, x0, x1, fascia, text, ink, col, parts, top=3.3, fh=.65):
    """A shop front laid on a wall that is already there: dark or lit glass, frames, stall riser, fascia. parts as in T.shop."""
    zf = top - fh
    F.rect(col, x0, x1, -.9, zf, -.03)
    tot, x = float(sum(p[1] for p in parts)), x0 + .12
    for i, (k, w) in enumerate(parts):
        w = w / tot * (x1 - x0 - .12)
        a, b = x, x + w - .12
        F.rect((P + "glass", "#ffb060" if i % 2 == 0 else "#000000"), a, b, .5 if k == "w" else .9, zf - .1, -.05)
        for j in range(1, max(1, int(w / 1.2))):
            m = a + (b - a) * j / max(1, int(w / 1.2))
            F.box(col, m - .03, m + .03, .5, zf - .1, .08, 0, "FLR")
        F.box(col, a - .12, a, -.6, zf, .1, 0, "FLR")
        x += w
    F.box(fascia, x0, x1, zf, top, .16, 0, always=True)
    F.text(text, (x0 + x1) / 2, zf + fh / 2, .18, .3, ink, (x1 - x0) * .8)


GROUP = "e1"       # ---------------------------------- east, s 1155 to 1211: one mapped outline, four buildings
CO = (1383.3, 1384.1)
def e1_edge(F, x0, x1, z1, ev, sb):
    F.box("#eeeeea", x0, x1, ev + .28, ev + .42, .14, 0, "FTB", always=True)
    F.box(B("#7d4334"), x0 + .4, x0 + 3.4, 2.5, 2.7, .02, 0, "FTB")
    T.shutter(F, x0 + .5, x0 + 3.1, .05, 2.45, "#8d9194")
    F.box("#2f5fa0", x1 - 7.5, x1 - 4.5, 2.65, 3.15, .08, 0, "FLRTB")
    F.text("CLINIC", x1 - 6, 2.9, .1, .26, "#f0f0ec", 2.6)
NB = 8
h(CO, "1950s-60s block, 2 storeys, flat roof: red-brown brick, white 3-light windows on both floors, stone sills, thin white parapet edge, blank rendered north flank", cut=(1150, 1187), wall=B("#84483a"), side=R("#d8d2c2"), kind="flat", eaves=6.2, parapet=.35, coping="#eeeeea", depth=11,
  up=[((i + .5) / NB, "c4") for i in range(NB)], gf=[("win", (i + .5) / NB, "c4") if i not in (0, 5) else ("door", (i + .5) / NB if i else .19, "#39424a", {"glazed": .6, "w": 1.3}) for i in range(NB)], sb=0, extra=e1_edge)
_tg = dict(col=B(RO), pat="#eeeeea", z0=5.5, hgt=2.2, half=2.1, d=.02, t=.5)
h(CO, "gabled parade, white timbers on the gable: shop with bright blue shutters and fascia", cut=(1187, 1191.8), sub=1, wall=B(RO), eaves=5.5, ridge=8.0, depth=9, up=[(.5, "c3")], shopf=dict(fascia="#2468c0", text="NEWS", parts=(("s", 3), ("s", 1)), shut="#2468c0", col="#dcdad2"), extra=gable(**_tg))
h(CO, "gabled parade: shop with a white shutter and black fascia", cut=(1191.8, 1196.6), sub=2, wall=B(RO), eaves=5.5, ridge=8.0, depth=9, up=[(.5, "c3")], stacks=("L",), shopf=dict(fascia="#1f2124", text="BARBER", parts=(("s", 3), ("d", 1)), shut="#dcdcd8", col="#dcdad2"), extra=gable(**_tg))
h(CO, "gabled parade: house with two black doors", cut=(1196.6, 1201.4), sub=3, wall=B(RO), eaves=5.5, ridge=8.0, depth=9, up=[(.5, "c3")], stacks=("R",), gf=[("door", .32, "#1f2022"), ("door", .68, "#1f2022")], extra=gable(**_tg))
h(CO, "food shop: red-orange brick, broad pebble-dashed gable, white windows, long pale grey fascia and dark shutters across the ground floor, blank tan side", cut=(1201.4, 1212), sub=4, wall=B(RO), side=R("#c4ab86"), eaves=5.5, ridge=8.1, depth=9,
  up=[(.2, "c3"), (.5, "c2"), (.8, "c3")], shopf=dict(fascia="#c9cccd", text="FOOD STORE", ink="#39424a", parts=(("s", 3), ("s", 2), ("s", 3)), shut="#3a3d40", col="#b9bcbd", fh=.7), extra=gable(.5, 3.6, 2.9, R("#c8b898"), d=.02, z0=5.4))

GROUP = "e2"       # ---------------------------------- east, s 1211 to 1257
_pb = R("#b5a78f")
ed((1384.9, 1385.2), "gabled bay house, pebble-dash grey-tan, dark door in the recess", _pb, g=_pb, kind="square", w=2.3)
ed((1387.0, 1388.3), "gabled bay house, all white", R(WHITE), g=R(WHITE), kind="square", flip=True)
ed((1390.2, 1391.7), "red tile-hung gable over a cream bay", B(RO), bayc=R(CREAM), g=C("#94492f"), kind="square")
ed((1393.3, 1395.0), "red and cream gabled bay house", B(RO), bayc=R(CREAM), g=R(CREAM), pat="#8a4a34", kind="square", flip=True)
ed((1396.5, 1398.4), "red and cream gabled bay house", B(RO), bayc=R(CREAM), g=R(CREAM), pat="#8a4a34", kind="square")
ed((1399.7, 1401.8), "red and cream gabled bay house, plain guess like its neighbours", B(RO), bayc=R(CREAM), g=R(CREAM), kind="square", flip=True, seen=PART)
h((1402.8, 1405.2), "chemist's shop, green fascia, glazed front, white shutter; two gables over", wall=B(RO), up=[(.25, "c3"), (.75, "c3")], eaves=5.6,
  shopf=dict(fascia="#2f7d4a", text="CHEMIST", ink="#f4f4f0", col="#ecebe4", parts=(("w", 3), ("d", 1), ("w", 3), ("s", 1.6)), shut="#e4e4e0", fh=.65),
  extra=gable(.25, 2.0, 2.2, R(CREAM), pat="#8a4a34", d=.02, z0=5.45, more=gable(.75, 2.0, 2.2, R(CREAM), pat="#8a4a34", d=.02, z0=5.45)), stacks=("L", "R"))
ed((1409.1, 1411.9), "red brick over cream, 2-storey square bay under a steep gable with toothed barge edge", R(CREAM), bayc=R(CREAM), gwall=R(CREAM), g=B(RO), kind="square", string=B(RO), teeth="tooth")
_bl = R("#4d5d72")
ed((1412.3, 1415.3), "the same house, dark grey-blue all over", _bl, g=_bl, trim="#4d5d72", kind="square", flip=True, garden=(.8, _bl), teeth="tooth")

GROUP = "e3"       # ---------------------------------- east, s 1257 to 1324
ed((1415.4, 1418.6), "gabled bay house, white with black sill bands", R(WHITE), g=R(WHITE), trim="#1f2022", kind="square", garden=(.8, R(WHITE)), teeth="tooth")
ed((1418.6, 1422.0), "gabled bay house, cream-white", R("#ece6d4"), g=R("#ece6d4"), kind="square", flip=True, garden=(.8, R("#ece6d4")), teeth="tooth")
ed((1421.8, 1425.4), "gabled bay house, cream with rust gable edge", R(CREAM), g=R(CREAM), barge="#96502e", kind="square", teeth="tooth")
ed((1424.9, 1428.8), "gabled bay house, pale pinkish grey", R("#cfc2bd"), g=R("#cfc2bd"), kind="square", flip=True, garden=(.8, R("#cfc2bd")), teeth="tooth")
ed((1434.0, 1427.0), "gabled bay house, red-brown (partly blurred in the picture)", B("#824536"), g=B("#824536"), kind="square", seen=PART)
ed((1429.9, 1436.0), "gabled bay house, plain guess (blurred in the picture)", R("#ddd5c2"), g=R("#ddd5c2"), kind="square", flip=True, seen=UNSEEN)
ed((1432.6, 1439.8), "gabled bay house, plain guess (blurred in the picture)", B("#8f4a38"), bayc=R(CREAM), g=R(CREAM), kind="square", seen=UNSEEN)
ed((1435.2, 1443.6), "red-orange brick with stone bands, orange-red front wall", B(RO), g=B(RO), kind="square", flip=True, string="#d8cdb4", garden=(.8, B("#b05a38")))
ed((1437.9, 1447.5), "dark red painted, white bands, steep gable over a 2-storey bay, black door", B(DRED), g=B(DRED), trim=WHITE, kind="square", string=WHITE, garden=(.8, B(DRED)))
h((1446.1, 1447.6), "dark red flat-fronted neighbour, white bands", SEEN, wall=B(DRED), string=WHITE, eaves=5.9, up=[(.25, "sash"), (.7, "sash")], head=WHITE, gf=[("win", .3, "c3"), ("door", .8, "#1f2022")], garden=(.8, B("#7d5f4b")), stacks=("L",))
ed((1444.3, 1457.6), "cream rendered, 2-storey bay", R(CREAM), kind="square", eaves=5.9)
ed((1448.0, 1463.3), "cream, steep gable over a 2-storey bay, toothed brown barge edge", R("#eadfc0"), g=R("#eadfc0"), barge="#5d4030", kind="square", eaves=5.9, teeth="tooth")
h((1451.6, 1469.0), "cream flat front, white door, black front wall", SEEN, wall=R(CREAM), eaves=5.7, up=[(.25, "sash"), (.7, "sash")], gf=[("win", .3, "c3"), ("door", .8, "#eceae4")], garden=(.8, R("#26282b")), stacks=("R",))

GROUP = "e4"       # ---------------------------------- east, s 1325 to 1375: one outline, the long parade
BR = (1485.5, 1471.0)
def half_round(F, mat, c, r, z, hh, y=-.06):
    p = [(c + r * math.cos(math.pi * i / 10), y, z + hh * math.sin(math.pi * i / 10)) for i in range(11)]
    F.f(mat, p)
    F.f(mat, [(x, .25, v) for x, _, v in p[::-1]])
    for a, b in zip(p, p[1:]):
        F.f("#dedbd0", [a, (a[0], .25, a[2]), (b[0], .25, b[2]), b][::-1])
def e4_long(F, x0, x1, z1, ev, sb):
    w = x1 - x0
    top = ev + .5
    for c, r in ((x0 + 2.6, 2.0), (x0 + w * .52, 2.6)):
        F.box(R(WHITE), c - r - 1.0, c + r + 1.0, top - .1, top + .45, .06, .25, "FKLRT", always=True)
        half_round(F, R(WHITE), c, r, top + .45, 1.0)
    F.box("#dedbd0", x0, x1, 3.35, 3.5, .1, 0, "FTB", always=True)
    u = w / 33.0
    rows = ((.3, 4.6, "s", "#a92f2c"), (5.0, 15.6, "f", "#23304f"), (16.0, 18.0, "d", DRED), (18.4, 25.4, "g", DRED), (25.8, 29.6, "s", "#23304f"))
    for a, b, k, c in rows:
        a, b = x0 + a * u, x0 + b * u
        if k == "f":
            flatshop(F, a, b, c, "CAR PARTS", "#f0f0ec", DRED, (("w", 3), ("d", 1.2), ("w", 3), ("w", 3)))
        elif k == "s":
            m = (a + b) / 2
            for p, q in ((a, b),) if c != "#23304f" else ((a, m - .15), (m + .15, b)):
                T.shutter(F, p, q, .05, 2.7, c, -.02)
                F.box(c, p, q, 2.7, 2.95, .2, 0)
        elif k == "d":
            F.rect(c, a, b, .02, 2.6, -.05)
            F.box("#3d1a1a", (a + b) / 2 - .02, (a + b) / 2 + .02, .02, 2.6, .07, 0, "FLR")
        else:
            for i in range(3):
                p = a + (b - a) * i / 3
                F.rect((P + "glass", "#ffb060" if i else "#000000"), p + .15, p + (b - a) / 3 - .15, .6, 2.6, -.04)
                F.box(c, p, p + .15, -.5, 2.8, .08, 0, "FLR")
    for x in (x0, x0 + 4.8 * u, x0 + 15.8 * u, x0 + 25.6 * u):
        F.box(DRED, x - .12, x + .12, -.6, 3.3, .13, 0, "FLRT")
h(BR, "long white rendered hall-like parade, 2 storeys: stepped parapet with two half-round pediments, small upper windows, red shutter, navy fascia over a dark red shop front, dark red doors, glazed bays, navy shutters, blank white end", cut=(1320, 1358), wall=R(WHITE), kind="flat", eaves=6.3, parapet=.5, depth=11,
  up=[((i + .5) / 12, "c2", "#ecebe4" if i < 6 else "#5a2420") for i in range(12)], gf=[], sb=0, extra=e4_long)
def e4_step(F, x0, x1, z1, ev, sb):
    c = (x0 + x1) / 2
    for i, r in enumerate((2.5, 1.7, .9)):
        r = min(r, (x1 - x0) / 2)
        F.box(R("#e6e5df"), c - r, c + r, ev + i * .65, ev + (i + 1) * .65, .04, .3, "FKLRT", always=True)
    F.chimney(R("#e6e5df"), c, .9, ev, ev + 3.0, .9, .6, 2)
h(BR, "white brick, stepped gable with a stack", cut=(1358, 1363), sub=1, wall=R("#e6e5df"), kind="flat", eaves=6.1, depth=11, up=[(.5, "c2")], gf=[("win", .5, "c2")], sb=0, extra=e4_step)
def e4_hall(F, x0, x1, z1, ev, sb):
    F.box("#e4e2da", x0, x1, -.9, .9, .04, 0, "FT", always=True)
    F.box("#4a6a8a", x0 + 1.0, x0 + 4.2, 2.72, 3.2, .07, 0)
    p, q = [min(HALL, key=lambda v: math.dist(v, e)) for e in CUT]
    D_ = T.Frame(p, q, (1470, 1495), F.y0)      # the splayed corner: the wall is the outline's own, the door stands on it
    D_.box("#e4e2da", 0, D_.W, T.BASE, .9, .04, 0, "FT", always=True)
    D_.rect(B(RO), 0, D_.W, ev, ev + .5, 0)
    D_.box("#d8d4c8", 0, D_.W, ev + .38, ev + .55, .08, .25, "FKLRTB", always=True)
    m = D_.W / 2
    D_.box("#e4e2da", m - .85, m + .85, -.3, 2.75, .06, 0, "FLRT")
    D_.rect("#23304f", m - .67, m + .67, .05, 2.6, -.075)
    D_.box("#161f36", m - .02, m + .02, .05, 2.6, .1, 0, "FLR")
    D_.rect((P + "glass", "#ffb060"), m - .6, m + .6, 2.12, 2.5, -.09)
    D_.box("#a9a498", m - .8, m + .8, -.6, .04, .35, 0, "FLRT")
    F.text("MEETING HALL", x0 + 2.6, 2.96, .09, .22, "#f0f0ec", 2.9)
# the corner by the signals is splayed, 4.4 m off the street front: the door stands there and the footway goes round it
_ha, _hb, _hc = (1456.7, 1474.1), (1485.0, 1514.5), (1488.8, 1513.4)
_u, _v = _n(_ha[0] - _hb[0], _ha[1] - _hb[1]), _n(_hc[0] - _hb[0], _hc[1] - _hb[1])
CUT = ((_hb[0] + _u[0] * 4.4, _hb[1] + _u[1] * 4.4), (_hb[0] + _v[0] * 2.4, _hb[1] + _v[1] * 2.4))
_w = _n(-(CUT[1][1] - CUT[0][1]), CUT[1][0] - CUT[0][0])
if _w[0] * (_ha[0] - CUT[0][0]) + _w[1] * (_ha[1] - CUT[0][1]) < 0:
    _w = (-_w[0], -_w[1])
HALL = CUT
h(BR, "red-orange brick end, 2 storeys, flat roof, metal small-paned windows with white sills, white plinth, dark blue door on the splayed corner", cut=(1363, 1380), sub=2, noclip=True, trim=(CUT[0], _w), wall=B(RO), kind="flat", eaves=6.4, parapet=.5, depth=11, frame="#5d6267", sill="#eeeeea",
  up=[(.17, "c3"), (.5, "c3"), (.83, "c3")], gf=[("win", .17, "c3"), ("win", .5, "c3"), ("win", .83, "c3")], sb=0, extra=e4_hall)

GROUP = "e5"       # ---------------------------------- east, s 1405 to 1445: the park corner
def e5_lodge(F, x0, x1, z1, ev, sb):
    for i in range(12):
        x = x0 + (x1 - x0 - .14) * i / 11
        F.box("#232425", x, x + .14, .7, ev, .03, 0, "FLR")
    for z in (.7, ev - .22):
        F.box("#232425", x0, x1, z, z + .16, .035, 0, "FTB")
    F.box(B("#7d5140"), x0, x1, -.9, .7, .05, 0, "FT", always=True)
    gable(.3, 2.2, 2.6, R(WHITE), "#232425", "#232425", .3, ev - .2, C("#6b4a3a"))(F, x0, x1, z1, ev, sb)
h((1512.5, 1539.3), "park lodge: black and white timbered, tile roof (only glimpsed through the trees)", PART, wall=R(WHITE), roof=C("#6b4a3a"), eaves=2.9, ridge=6.2, up=[], z1=2.7, gf=[("win", .3, "c3"), ("door", .55, "#1f2022"), ("win", .8, "c3")], sb=0, stacks=(.6,), extra=e5_lodge)
h((1527.9, 1559.6), "small park kiosk building: buff-brown brick, low pointed slate roof", SEEN, wall=K("#a08458"), roof=S("#5b5e64"), kind="hip", eaves=2.9, ridge=5.0, up=[], z1=2.7, gf=[("win", .22, "c2"), ("door", .5, "#3f5a48", {"w": 1.2}), ("win", .78, "c2")], sb=0)

GROUP = "e6"       # ---------------------------------- east, s 1497 to 1525
_tf = dict(pat="#eeeeea", kind="cant", garden=(.8, B("#7d5f4b"), None, "#eeeeea"))
ed((1547.9, 1629.4), "red-orange brick, bays and a white timber-pattern gable painted dark blue", B(RO), bayc=R(CREAM), g=R("#33476a"), **_tf)
ed((1539.4, 1633.0), "red-orange brick, cream bays, timber-pattern gable", B(RO), bayc=R(CREAM), g=B(RO), flip=True, **_tf)
ed((1539.1, 1637.4), "red-orange brick, white bays, timber-pattern gable", B(RO), bayc=R(WHITE), g=B(RO), **_tf)
ed((1538.7, 1641.7), "red-orange brick, cream bays, timber-pattern gable", B(RO), bayc=R(CREAM), g=B(RO), flip=True, **_tf)
ed((1538.4, 1645.9), "all grey-blue painted bay house", R("#8296a8"), g=R("#8296a8"), pat="#eeeeea", garden=(.7, R("#8296a8")))
h((1538.0, 1650.3), "corner of Stuart Road: red brick gable over a one-storey white shop front, black fascia, red-edged upper window", SEEN, wall=B(RO), eaves=5.4, frame="#a92f2c", up=[(.5, "c3")], stacks=("L",), shopf=dict(fascia="#1f2124", text="FISHING TACKLE", col="#ecebe4", parts=(("w", 3), ("d", 1))),
  extra=gable(.5, 1.9, 2.2, B(RO), d=.02, z0=5.35))

GROUP = "e7"       # ---------------------------------- east, s 1538 to 1587
def stuart_side(F, x0, x1, z1, ev, sb):
    """The side to Stuart Road: white wall with a small grey-black shop, then a red-orange brick gable behind it."""
    S_ = T.Frame((1546.3, 1666.3), (1555.4, 1665.8), (1551, 1670), max(ground(1546.3, 1665.8), ground(1555.4, 1665.3)) + .12)
    W_, c0 = S_.W, S_.loc((1546.3, 1666.3))[0]
    street = 1 if c0 > W_ / 2 else -1          # which end is the Canterbury Street end
    X_ = lambda d: c0 - street * d             # metres back from it
    a, b = sorted((X_(.1), X_(3.7)))
    S_.box(R(WHITE), a - .1, b + .1, T.BASE, 4.9, .05, 0, "FLRT", always=True)
    zf = 2.95
    S_.box("#2b2e31", a, b, -.6, zf, .09, 0, "FLRT", always=True)
    S_.rect((P + "glass", "#ffb060"), a + .15, b - 1.35, .6, 2.3, -.11)
    S_.box("#4a4e52", (a + b - 1.2) / 2 - .03, (a + b - 1.2) / 2 + .03, .6, 2.3, .13, 0, "FLR")
    S_.rect("#4a4e52", b - 1.2, b - .15, .05, 2.3, -.11)
    S_.rect((P + "glass", "#000000"), b - 1.05, b - .3, 1.0, 2.2, -.125)
    S_.box("#1f2124", a, b, 2.4, zf, .2, 0, always=True)
    S_.text("REPAIRS", (a + b) / 2, 2.68, .22, .26, "#e6e6e0", (b - a) * .8)
    S_.rect("#ecebe4", (a + b) / 2 - .65, (a + b) / 2 + .65, 3.35, 4.6, -.07)
    S_.rect((P + "glass", "#000000"), (a + b) / 2 - .57, (a + b) / 2 + .57, 3.43, 4.52, -.085)
    c = X_(6.3)
    slab(S_, c, 2.45, 2.0, (B(RO), B(RO)), 5.0, 7.0, 3.4, -.08, T.BASE, S("#5b5e64"))
    for z in (.9, 3.4):
        S_.rect("#ecebe4", c - .7, c + .7, z, z + 1.35, -.1)
        S_.rect((P + "glass", "#000000"), c - .62, c + .62, z + .08, z + 1.27, -.115)
        S_.rect("#ecebe4", c - .03, c + .03, z, z + 1.35, -.13)


ed((1542.4, 1672.5), "corner of Stuart Road: grey and white bay house; on the Stuart Road side a white wall with a small grey-black shop front and a red-orange brick gable behind it", R("#d3d5d6"), bayc=R(WHITE), g=R("#8d9296"), kind="cant", more=stuart_side)
t3((1551.3, 1674.4), "red-orange brick, cream bay, curved white front wall", B(RO), R(CREAM), garden=(.7, R(WHITE), "bend"))
t3((1550.7, 1674.5), "dark red tile-hung upper front, brown hood across the whole front", C("#8a3f30"), R("#d8cdb4"), full=True, hood=C("#6b4a3a"), flip=True, gwall=B(RO), string="#6b4a3a")
t3((1545.1, 1680.8), "red brick, pale grey bay", B(RO), R("#c9cccd"))
t3((1546.5, 1685.0), "white painted, dark hood", R("#e6e5df"), R(WHITE), flip=True, garden=(.7, R(WHITE)))
t3((1547.9, 1689.1), "tan painted", R("#c4a27c"), R("#c4a27c"))
t3((1549.3, 1693.2), "red brick, black bay", B(RO), "#1f2022", flip=True)
t3((1550.7, 1697.4), "red brick, cream and brown bay", B(RO), R(CREAM), hood=C("#6b4a3a"))
t3((1552.1, 1701.5), "red brick, yellow bay", B(RO), R("#d9b84e"), flip=True)
t3((1553.4, 1705.6), "red-orange brick, small hooded bay", B(RO), R("#dedbd0"))

GROUP = "e8"       # ---------------------------------- east, s 1582 to 1639
t3((1554.8, 1709.8), "red-orange brick, small hooded bay", B(RO), R("#dedbd0"), flip=True)
t3((1556.2, 1713.9), "dark red painted", B(DRED), R("#e4e2da"))
t3((1557.6, 1718.1), "grey-blue, small railings on the front wall", R("#8296a8"), flip=True, garden=(.6, R("#8296a8"), "#1b1c1e"))
t3((1559.0, 1722.2), "cream, black hood", R(CREAM), hood="#1f2022")
h((1560.4, 1726.3), "brown-tan, glazed porch across the ground floor", SEEN, wall=R("#a98e6d"), eaves=5.4, up=[(.5, "c3")], gf=[], sb=.95, extra=porch("#eeeeea"), stacks=("L",))
_bp = R("#cbb68e")
t3((1561.6, 1730.3), "buff pebble-dash, brown tile hood", _bp, hood=C("#6b4a3a"), full=True)
h((1562.9, 1734.3), "slate-blue, glazed porch", SEEN, wall=R("#62768a"), eaves=5.4, up=[(.5, "c3")], gf=[], sb=.95, extra=porch("#eeeeea"), stacks=("R",))
t3((1564.2, 1738.6), "white", R(WHITE), garden=(.7, R(WHITE)))
t3((1565.7, 1742.8), "white, grey hood, blue-tinted glass", R(WHITE), hood="#7d8388", flip=True, garden=(.7, R(WHITE)))
h((1567.0, 1746.8), "pale house, glazed porch", SEEN, wall=R("#ece9e0"), eaves=5.4, up=[(.5, "c3")], gf=[], sb=.95, extra=porch("#eeeeea"), stacks=("L",))
_tan = R("#c29d72")
h((1568.5, 1751.0), "corner of Crosley Road: wide tan rendered house, 2 bays, one canted bay with a dark hood, tall stack, tan wall with low black railings", SEEN, wall=_tan, eaves=5.5, up=[(.25, "c3"), (.75, "c3")], stacks=("R",),
  gf=[("cant", .25, 2.6, {"roof": S("#3b3d40"), "rise": .55, "top": 2.65}), ("door", .5, "#eceae4", {"surround": "#dedbd0"}), ("win", .78, "c3")], garden=(.6, _tan, "#1b1c1e"))

GROUP = "e9"       # ---------------------------------- east, s 1650 to 1700
_slg = "#4a5058"
def e9_pub(F, x0, x1, z1, ev, sb):
    # the painted ground floor goes round on to Crosley Road
    F.box(_slg, x0 - .04, x0, -.9, 3.1, 0, 7.5, "L")
    F.box("#5d646c", x0 - .1, x0, 3.0, 3.2, 0, 7.5, "LTB")
h((1589.3, 1763.8), "former public house or shop, corner of Crosley Road: yellow-brown stock brick, hipped brown tile roof, dark slate-grey painted ground floor with a cornice", SEEN, wall=K("#a08458"), roof=C("#54483e"), kind="hip", eaves=5.9, up=[(.5, "2sash")],
  shopf=dict(fascia=_slg, text="", col=_slg, wall=_slg, parts=(("w", 2), ("d", 1)), riser=.8, fh=.4), stacks=("R",), extra=e9_pub)
h((1586.3, 1771.9), "attached 2-storey house, cream", SEEN, wall=R(CREAM), up=[(.5, "c3")], gf=[("win", .34, "c3"), ("door", .84, "#eceae4")], stacks=("R",))
h((1589.0, 1775.2), "brown-yellow brick, white bay", SEEN, wall=K("#a08458"), up=[(.5, "c3")], gf=[("cant", .36, 2.2, {"wall": R(WHITE), "top": 2.7, "d": .45}), ("door", .85, "#eceae4")], sb=.45)
h((1591.8, 1778.4), "white rendered house", SEEN, wall=R(WHITE), up=[(.5, "c3")], gf=[("win", .34, "c3"), ("door", .84, "#39424a")], stacks=("L",))
YEL = "#f0c419"
def yfront(F, x0, x1, H=4.1):
    F.box(YEL, x0 - .1, x1 + .1, H - .95, H + .05, .35, 0, "FLRTB", always=True)
    F.box("#8d9194", x0, x1, -.9, .55, .03, 0, "FT", always=True)
def garage_l(ring, y):
    """Left wing of the garage: white, brown hipped tile roof, big yellow board."""
    d, a, c = front(ring)
    F = T.house(ring, (a, c), y, wall=R(WHITE), roof=C("#6b4a3a"), kind="hip", eaves=3.4, ridge=5.2, up=[], z1=2.9, gf=[("win", .3, "c3"), ("door", .78, "#39424a", {"glazed": .6})], sb=0)
    F.box("#8d9194", 0, F.W, -.9, .5, .03, 0, "FT", always=True)
    F.box(YEL, .3, F.W - .3, 2.7, 3.7, .24, 0, always=True)
    F.text("TYRES  MOT", F.W / 2, 3.2, .26, .42, "#1f2022", F.W - 1)
    return y + 5.2
h((1599.5, 1777.5), "tyre and MOT garage, left wing: white, grey plinth, brown hipped tile roof, big yellow board", SEEN, custom=garage_l)
GCUT = ((1611.54, 1798.21), (.774, -.632))


def garage_m(ring, y):
    """Back range and right wing round the forecourt."""
    r = T._ccw(ring)
    T.body(R(WHITE), ring, y + T.BASE, y + 4.1, cap=G("#7d8083"))
    cen = (1617.0, 1780.0)
    k = sorted(ring, key=lambda q: abs((q[0] - GCUT[0][0]) * GCUT[1][0] + (q[1] - GCUT[0][1]) * GCUT[1][1]))[:2]
    g0, g1 = sorted(k, key=lambda q: q[1])      # the two ends of the cut along the carriageway
    for a, c, kind in (((1606.2, 1772.1), (1603.1, 1783.6), "p"), ((1603.1, 1783.6), (1614.6, 1786.7), "w"), ((1614.6, 1786.7), g0, "s"), (g0, g1, "g")):
        F = T.Frame(a, c, cen if kind != "w" else (1610, 1778), y)
        yfront(F, 0, F.W)
        if kind == "s":
            for i in range(4):
                x = .5 + (F.W - .7) / 4 * i
                T.shutter(F, x, x + (F.W - .7) / 4 - .35, .02, 3.05, YEL, -.02)
        else:
            n = max(1, int(F.W / 2.4))
            for i in range(n):
                x = F.W * (i + .5) / n
                if kind == "p":
                    continue
                F.rect("#e4e4e0", x - .95, x + .95, .7, 2.85, -.035)
                F.rect((P + "glass", "#ffb060" if i % 2 else "#000000"), x - .87, x + .87, .78, 2.77, -.05)
                F.rect("#e4e4e0", x - .03, x + .03, .7, 2.85, -.06)
        if kind == "g":
            F.text("TYRES  MOT", F.W / 2, 3.62, .37, .5, "#1f2022", F.W - 1)
        elif kind == "s":
            F.text("TYRES  EXHAUSTS  MOT", F.W / 2, 3.62, .37, .5, "#1f2022", F.W - 3)
    return y + 4.2
h((1617.8, 1761.1), "tyre and MOT garage round its forecourt: white, grey plinth, 4 bright yellow roller shutters, glazed offices, deep yellow fascia all round", SEEN, custom=garage_m, trim=GCUT)   # its corner is mapped on the carriageway: 2.4 m less, which leaves 1.9 m of footway
PURP = "#5b3a80"
# Both outlines run on to the carriageway at the corner: they are cut off at a splay 3.3 m in. The two shops are drawn as
# one block under one hipped tile roof; the end unit has the splayed front.
SPLAY = ((1628.41, 1823.70), (.819, -.573))
CA, CB, CC, CE = (1629.5, 1814.0), (1627.03, 1821.73), (1633.14, 1830.47), (1637.7, 1816.7)
CY = []


def upper(F, xs, w=1.7):
    for x in xs:
        F.rect("#ecebe4", x - w / 2, x + w / 2, 3.7, 5.0, -.03)
        F.rect((P + "glass", "#000000"), x - w / 2 + .08, x + w / 2 - .08, 3.78, 4.92, -.05)
        F.rect("#ecebe4", x - .03, x + .03, 3.7, 5.0, -.06)


def corner_a(ring, y):
    block = [CA, CB, CC, CE]
    y = max(ground(*q) for q in (CA, CB, CC)) + .12
    CY[:] = [y]
    low = min(ground(*q) for q in block) - y - .25
    T.body(R(WHITE), block, y + min(-.9, low), y + 5.6, skip=[(CB, CC)])
    T.roof(C("#7a4a38"), R(WHITE), [CC, CE, CA, CB], y + 5.6, 2.4, "hip")
    F = T.Frame(CA, CB, (1633, 1820), y)
    flatshop(F, .05, F.W - .05, PURP, "OFFICES", "#f0f0ec", "#4a2f69", (("w", 3), ("d", 1.1), ("w", 3), ("w", 3)))
    upper(F, [F.W * t for t in (.2, .5, .8)])
    F.box("#2b2d30", 0, F.W, 5.45, 5.57, .1, 0, "FTB")
    F.chimney(B("#a03e2c"), F.W * .5, 4.6, 6.6, 9.4, .6, 1.2, 4)
    return y + 8.0


def corner_b(ring, y):
    y = CY[0]
    F = T.Frame(CB, CC, (1632, 1822), y)
    F.wall(R(WHITE), 0, F.W, 3.1, 5.6)
    T.shop(F, 0, F.W, fascia="#1f2124", text="HAIR", col="#1f2124", parts=(("w", 3), ("d", 1.1), ("w", 3), ("p", .8)))      # a blank pier at the sharp corner
    upper(F, (F.W * .27, F.W * .73), 1.9)
    for t in (.27, .73):
        gable(t, 1.95, 1.75, R(WHITE), pat="#4a443c", d=.02, z0=5.3, roof=C("#7a4a38"))(F, 0, F.W, 3.1, 5.6, 0)
    return y + 7.4


GROUP = "e10"      # ---------------------------------- the Watling Street corner
h((1637.7, 1816.7), "corner shops with Watling Street: purple office front, white upper floor, tile roof, tall red pot stack", SEEN, custom=corner_a, trim=SPLAY)
h((1625.7, 1825.6), "end unit, corner of Chester Road: white rendered upper floor, two white timbered gables, black shop front", SEEN, custom=corner_b, toward=_n(-.819, .573), trim=SPLAY)

GROUP = "w1"       # ---------------------------------- west, s 1195 to 1252
_cy = R("#e3d29c")
ed((1365.1, 1388.1), "corner of Chaucer Road: pale grey rendered end house, blank side, white door", R("#c9cccd"), door="#eceae4", kind="cant", flip=True, garden=(.9, R("#c9cccd")))
for _p, _f in (((1368.5, 1391.2), False), ((1371.9, 1394.4), True)):
    ed(_p, "cream-yellow pair: 2-storey square bay with stone columns, timbered gable, band of crazy stonework, dark red wall with black railings", _cy, g=R(CREAM), pat="#5d4030", kind="square", flip=not _f, trim="#d3c8a8", garden=(.7, B(DRED), "#1b1c1e"), string=Q("#a59a80"))
def blue_porch(F, x0, x1, z1, ev, sb):
    y = sb - 1.0
    F.box(W("#eeeeea"), x0, x1, 2.35, 2.85, -y, sb, always=True)
    F.f(S("#5b5e64"), [(x0 - .05, y - .1, 2.85), (x1 + .05, y - .1, 2.85), (x1 + .05, sb, 3.3), (x0 - .05, sb, 3.3)])
    for x in (x0 + .02, (x0 + x1) / 2, x1 - .14):
        F.box("#eeeeea", x, x + .12, -.4, 2.35, -y, y + .12, "FKLR")
# one painted gable over the pair, on the party wall
for _p, _d, _f in (((1375.2, 1397.5), "#1f2022", True), ((1378.7, 1400.4), "#4b1f24", False)):
    h(_p, "white brick, sky-blue painted gable, white boarded porch across the ground floor, black and dark maroon doors", SEEN, wall=R("#e6e5df"), eaves=5.6, up=[(.5, "2sash")], gf=[("win", .66 if _f else .34, "c3"), ("door", .16 if _f else .84, _d)],
      garden=(.8, B("#7d5f4b")), sb=0, stacks=("L",) if _f else (), extra=gable(0, 2.3, 2.4, R("#6fb0dc"), d=.02, z0=5.45, more=blue_porch) if _f else blue_porch)
ed((1382.5, 1403.6), "red-orange brick, cream stone bays with a moulded cornice, white windows", B(RO), bayc=R(CREAM), flip=True)
ed((1385.7, 1406.6), "white brick house, black arched door", R("#e6e5df"), bayc=R("#e6e5df"), dopt={"arch": "round", "surround": "#1f2022"})
ed((1389.4, 1410.2), "bay house, plain guess like its neighbours", R("#ddd5c2"), g=R("#ddd5c2"), kind="cant", flip=True, seen=UNSEEN, m2=63)
ed((1389.4, 1410.2), "bay house, plain guess like its neighbours", B(RO), bayc=R(CREAM), kind="cant", seen=UNSEEN, m2=68)
ed((1392.8, 1413.5), "bay house, plain guess like its neighbours", R(WHITE), g=R(WHITE), kind="cant", flip=True, seen=UNSEEN)
ed((1395.9, 1417.0), "bay house, plain guess like its neighbours", B("#8f4a38"), bayc=R(CREAM), kind="cant", seen=UNSEEN)

GROUP = "w2"       # ---------------------------------- west, s 1247 to 1275
ed((1399.0, 1420.4), "dark brown bay house", B("#5a4034"), bayc=B("#5a4034"), flip=True, seen=PART)
ed((1402.0, 1423.8), "cream-yellow, white bay", _cy, bayc=R(WHITE))
ed((1405.0, 1427.4), "dark red painted, beige bay under a small hipped roof", B(DRED), bayc=R("#d2c3a4"), flip=True, garden=(.9, "#e6e5df"))
ed((1407.8, 1430.8), "honey-coloured stone cladding, 2-storey canted bay, white door", Q("#c9a468"), door="#eceae4")
_lav = R("#8d8ba6")
ed((1410.7, 1434.4), "tall slate-lavender house, steep gable with scalloped barge boards, 2-storey bay, black wedge heads, arched black door with toothed quoins, wall with black railings", _lav, g=_lav, trim="#1f2022", flip=True, eaves=6.0, dopt={"arch": "round", "surround": "#1f2022"}, garden=(.7, B("#7d5f4b"), "#1b1c1e"), teeth="scallop", more=quoined(.18))
h((1413.7, 1438.1), "corner of Cowper Road: white boarded finish, big ground-floor bay", SEEN, wall=W("#eeeeea"), eaves=5.8, up=[(.5, "c4")], gf=[("cant", .4, 2.9, {"wall": W("#eeeeea"), "roof": S(), "rise": .55, "top": 2.65}), ("door", .88, "#eceae4")], garden=(.8, R(WHITE)), stacks=("L",))

GROUP = "w3"       # ---------------------------------- west, s 1289 to 1335
def w3_gable(F, x0, x1, z1, ev, sb):
    F.box("#3a4a66", x1, x1 + .1, 2.5, 3.0, 0, 4.0, "LRFKTB")
h((1423.5, 1452.4), "corner of Cowper Road: gabled red brick shop, new orange-red tile roof, dark blue front", SEEN, wall=B(RO), roof=C("#b0532f"), eaves=5.5, up=[(.5, "c3")], stacks=("L",), shopf=dict(fascia="#23304f", text="UPHOLSTERY", col="#23304f", parts=(("w", 3), ("d", 1), ("w", 1))),
  extra=gable(.5, 2.0, 2.2, B(RO), d=.02, z0=5.4, roof=C("#b0532f"), more=w3_gable))
bx((1426.1, 1456.2), "red-orange brick terrace: paired upper windows with white stone heads, raised ground floor, white boarded box bay under a small tiled roof", B(RO))
bx((1428.7, 1459.8), "the same house painted grey", R("#96999b"), flip=True, garden=(.95, "#8d9194"))
bx((1431.4, 1463.8), "red-orange brick, box bay, red tiled steps", B(RO))
bx((1433.9, 1467.5), "red-orange brick, grey-roofed box bay", B(RO), roof=S(), flip=True)
ed((1436.5, 1471.3), "cream house with a stone bay", R(CREAM), bayc=R("#d3ccb8"))
ed((1439.1, 1475.1), "white bay house", R(WHITE), flip=True, garden=(.9, R(WHITE)))
bx((1441.7, 1478.9), "red-orange brick, box bay (order in the row uncertain)", B(RO), seen=PART)
bx((1444.2, 1482.6), "red-orange brick, box bay (order in the row uncertain)", B(RO), flip=True, seen=PART)
bx((1446.8, 1486.4), "white painted, box bay", R("#e6e5df"))

GROUP = "w4"       # ---------------------------------- west, s 1334 to 1384
bx((1449.4, 1490.2), "red-orange brick, white box bay", B(RO), flip=True)
bx((1452.0, 1494.0), "white pebble-dash, brown timber box bay, brown door", R("#e4e2da"), box="#6b4a32", door="#5d4030")
bx((1454.6, 1497.8), "red-orange brick, white box bay, round clipped bush", B(RO), flip=True)
def red_porch(F, x0, x1, z1, ev, sb):
    y = sb - 1.0
    F.box("#6e2b29", x0 + .05, x1 - .05, 2.45, 2.8, -y, sb, always=True)
    F.f(C("#6b4a3a"), [(x0, y - .1, 2.8), (x1, y - .1, 2.8), (x1, sb, 3.25), (x0, sb, 3.25)])
    for i in range(4):
        x = x0 + .08 + (x1 - x0 - .28) * i / 3
        F.box("#6e2b29", x, x + .12, -.3, 2.45, -y, y + .12, "FKLR")
h((1457.2, 1501.5), "muted maroon-pink, dark red timber porch across the whole front", SEEN, wall=R("#a5666a"), eaves=5.8, up=[(.5, "2sash")], head="#ecebe4", gf=[("win", .34, "c3"), ("door", .84, "#5d2f2c", {"up": .3})], sb=0, extra=red_porch, stacks=("L",))
bx((1459.8, 1505.3), "red brick pair, white box bays", B(RO), flip=True, door="#eceae4")
bx((1462.4, 1509.1), "red brick pair, white box bay, grey-blue door", B(RO), door="#6a7f94")
bx((1465.0, 1512.9), "white painted brick, dark brown box bay", R("#e6e5df"), box="#4a3226", flip=True, garden=(.9, R(WHITE)))
def ramp(F, x0, x1, z1, ev, sb):
    if T.FAR:
        return
    for y in (-.5, -1.7):
        for i in range(4):
            x = x0 + .3 + (x1 - x0 - 1.7) * i / 3
            F.box(YEL, x, x + .05, -.3, .95, -y, y + .05, "FKLR")
        for z in (.5, .92):
            F.box(YEL, x0 + .3, x1 - 1.35, z, z + .05, -y, y + .05, "FKTB")
h((1467.6, 1516.6), "dark red painted brick, white chemist's shop front, green lettering on white, yellow ramp rails", SEEN, wall=B(DRED), eaves=5.6, up=[(.5, "2sash")], head="#ecebe4", stacks=("R",), sb=0, shopf=dict(fascia="#f0f0ec", text="PHARMACY", ink="#2f7d4a", col="#eeeeea", parts=(("w", 3), ("d", 1.1))), extra=ramp)
_ph = C("#6b4a3a")
ed((1470.2, 1520.4), "white and black gabled bay house", R(WHITE), g=R(WHITE), trim="#1f2022", barge="#1f2022", hood=_ph)
ed((1472.8, 1524.2), "Edwardian terrace: red-orange brick, 2-storey canted bay in black and white, door under a pointed hood", B(RO), bayc=R(WHITE), trim="#1f2022", hood=_ph, flip=True)
ed((1475.3, 1528.0), "Edwardian terrace house, red-orange brick, black and white trim", B(RO), bayc=R(WHITE), trim="#2a2b2d", hood=_ph)

GROUP = "w5"       # ---------------------------------- west, s 1385 to 1450
ed((1477.9, 1531.8), "Edwardian terrace house, all white", R(WHITE), hood=_ph, flip=True, garden=(.9, R(WHITE)))
ed((1480.5, 1535.5), "Edwardian terrace house, red-orange brick, black trim", B(RO), trim="#1f2022", hood=_ph)
ed((1483.1, 1539.3), "Edwardian terrace house, red-orange brick, cream trim", B(RO), bayc=R(CREAM), trim=CREAM, hood=_ph, flip=True)
ed((1485.7, 1543.1), "Edwardian terrace house, black and cream trim", B(RO), bayc=R(CREAM), trim="#1f2022", hood=_ph)
ed((1488.3, 1546.9), "Edwardian terrace house, dark red and cream", B(DRED), bayc=R(CREAM), trim=CREAM, hood=_ph, flip=True)
_fl = dict(kind="cant", garden=(.8, G("#8d8a82"), None, "#cfcabb"))
ed((1478.5, 1564.1), "Edwardian gabled house, plain guess like its neighbours", B(RO), bayc=R(CREAM), g=R(CREAM), seen=UNSEEN, **_fl)
ed((1487.1, 1563.8), "Edwardian gabled house, pale", R("#ddd9cc"), g=R("#ddd9cc"), flip=True, seen=PART, **_fl)
ed((1483.2, 1569.8), "Edwardian gabled house, white with red trim", R(WHITE), g=R(WHITE), trim="#a92f2c", barge="#a92f2c", **_fl)
ed((1490.6, 1572.9), "Edwardian gabled house, dark red with slate-grey bay, new red tile roof", B(DRED), bayc=R("#5d646c"), g=R("#5d646c"), roof=C("#a8492f"), flip=True, **_fl)
ed((1486.7, 1579.3), "Edwardian gabled house, red-orange brick with tan stone bays", B(RO), bayc=R("#cdb58c"), g=B(RO), **_fl)
ed((1493.8, 1581.5), "Edwardian gabled house, grey-lavender, timber-pattern gable, white door", R("#a3a1b4"), g=R("#a3a1b4"), pat="#ecebe4", door="#eceae4", flip=True, **_fl)
ed((1488.6, 1589.5), "Edwardian gabled house, grey painted brick, white boarded gable", R("#96999b"), g=W("#eeeeea"), **_fl)
ed((1497.7, 1590.6), "Edwardian gabled house, cream", R(CREAM), g=R(CREAM), flip=True, **_fl)

GROUP = "w6"       # ---------------------------------- west, s 1450 to 1532
h((1501.1, 1600.5), "corner shop, long cream-white rendered 2-storey building, front gable, green and white fascia, picture panels in the windows", SEEN, wall=R("#ece6d4"), eaves=5.6, ridge=8.2, up=[(.15, "c3"), (.5, "c3"), (.85, "c3")], sb=0,
  shopf=dict(fascia="#3f8a52", text="CONVENIENCE STORE", ink="#f4f4f0", col="#eeeeea", parts=(("w", 3), ("d", 1.2), ("w", 3), ("w", 3)), fh=.65, back="#6f8f5a"), extra=gable(.5, 2.6, 2.6, R("#ece6d4"), d=.02, z0=5.45))
VI = (1512.3, 1607.9)
def villa(F, x0, x1, z1, ev, sb):
    c = (x0 + x1) / 2
    F.box("#d2bc92", c - .55, c + .55, 5.0, 5.7, .06, 0)
    for x in (c - 1.0, c + .94):
        for i in range(4):
            F.box("#a92f2c", x, x + .05, .0, .95, -sb + .25 + i * .35, sb - .2 - i * .35, "FKLR")
        F.beam("#a92f2c", (x + .02, sb - 1.35, .75), (x + .02, sb - .1, 1.35), .06)
h(VI, "detached villa, corner of Eva Road: red-orange brick, 3 bays, central brick gable with a small stone panel, tan stone heads, two stone-corniced ground bays, dark tile roof, two tall stacks, crimson double door up 4 steps with red handrails", cut=(1466, 1484), wall=B(RO), roof=C("#4e3a32"), eaves=6.0, ridge=8.6, sb=.6, depth=11,
  up=[(.17, "2sash"), (.5, "sash2"), (.83, "2sash")], head="#cdb58c", stacks=("L", "R"), garden=(.7, B("#7a4a3a")),
  gf=[("square", .18, 2.7, {"wall": R("#cdb58c"), "top": 2.8, "cornice": .28}), ("door", .5, "#b01f2c", {"w": 1.4, "up": .6, "h": 2.2, "surround": "#cdb58c"}), ("square", .82, 2.7, {"wall": R("#cdb58c"), "top": 2.8, "cornice": .28})],
  extra=gable(.5, 1.7, 2.3, B(RO), "#4e3a32", d=.02, z0=5.8, roof=C("#4e3a32"), more=villa))
h(VI, "surgery: low modern one-storey front, white and brick, ramp and rails; plain cream gable behind", cut=(1484, 1494), sub=1, wall=R(WHITE), gwall=B("#96533f"), side=R(CREAM), kind="flat", eaves=3.2, up=[], z1=2.9, sb=0, depth=7,
  gf=[("door", .25, "#39424a", {"w": 1.2, "glazed": .7}), ("win", .7, "c3", {"h": 1.2})], extra=lambda F, x0, x1, z1, ev, sb: (F.box("#4a6a8a", x0 + .4, x0 + 2.8, 2.45, 2.8, .06, 0), F.text("SURGERY", x0 + 1.6, 2.63, .08, .2, "#f0f0ec", 2.2), None if T.FAR else [F.box("#8d9194", x0 + .2 + i * .9, x0 + .25 + i * .9, -.3, .95, 1.4, -1.35, "FKLR") for i in range(5)]))
ed((1517.6, 1624.5), "red brick gabled bay house, dark trim", B(RO), g=B(RO), trim="#2a2b2d", barge="#2a2b2d", w=2.9)
ed((1518.8, 1630.8), "larger red-orange brick pair: black-painted 2-storey bays and gable, black double door, black railings on a dark wall", B(RO), bayc="#232425", g=R("#232425"), trim="#1f2022", barge="#1f2022", flip=True, w=2.9, garden=(.7, B("#4a3a34"), "#1b1c1e"))
ed((1520.0, 1637.0), "the other house of the pair, black bays and gable", B(RO), bayc="#232425", g=R("#232425"), trim="#1f2022", barge="#1f2022", w=2.9, garden=(.7, B("#4a3a34"), "#1b1c1e"))
ed((1514.1, 1648.1), "dark red painted brick, cream bay, black door", B(DRED), bayc=R(CREAM), kind="cant")
ed((1523.0, 1650.7), "yellow-brown brick, cream stone bay, brown windows and door", K("#a08458"), bayc=R("#d9cfb4"), door="#5d4030", frame="#5d4030", flip=True)
t3((1524.1, 1655.0), "pebble-dash tan, grey hood, white bay", R("#c2aa86"), R(WHITE), hood="#7d8388")
h((1525.1, 1659.4), "corner house: white ground-floor extension, rough brown brick wall beside it", SEEN, wall=R("#d8cfb8"), eaves=5.6, up=[(.5, "c3")], stacks=("L",), sb=0, gf=[("door", .2, "#eceae4"), ("win", .62, "c3")], gwall=R(WHITE), garden=(1.0, B("#75553f")))

GROUP = "w7"       # ---------------------------------- west, s 1541 to 1590
h((1531.8, 1674.0), "corner house with a trade front (seen only as a pin on the map), plain guess", UNSEEN, wall=R("#e4e0d4"), up=[(.5, "c3")], shopf=dict(fascia="#39424a", text="BARBER", col="#dcdad2"), stacks=("R",))
t3((1533.1, 1678.6), "cream-white, brick bay", R("#ece6d4"), B(RO))
t3((1534.4, 1683.2), "red-orange brick, white stone bay", B(RO), R(WHITE), flip=True, up=[(.5, "2sash")])
t3((1535.7, 1687.8), "white rendered, wide ground bay under a moulded cornice, glazed door", R(WHITE), dopt={"glazed": .7}, garden=(.7, R(WHITE)))
h((1537.0, 1692.3), "grey-brown pebble-dash, plain front, recessed white door", SEEN, wall=R("#9d9180"), eaves=5.6, up=[(.5, "c3")], gf=[("win", .34, "c3"), ("door", .84, "#eceae4")], stacks=("R",), garden=(.7, B("#7d5f4b")))
t3((1538.5, 1696.8), "brown brick, cream bay, metal gate", B("#75553f"), R(CREAM))
def w7_club(F, x0, x1, z1, ev, sb):
    F.box("#dcdad2", x0 + 5.2, x0 + 7.9, 2.65, 2.8, 1.2, 0)
    F.box("#2f5fa0", x0 + 9, x0 + 11.6, 2.5, 3.1, .07, 0)
    F.text("SOCIAL CLUB", x0 + 10.3, 2.8, .09, .24, "#f0f0ec", 2.3)
    F.cyl("#eeeeea", x0 + 1.0, -1.0, -.5, 7.0, .06, .04, 6)
h((1540.5, 1704.0), "long one-storey 1960s-70s brown brick hall or club, low pitched grey-green sheet roof, white windows, small canopy, blue board, white flag pole", SEEN, wall=B("#75553f"), roof=G("#7d897c"), kind="y", eaves=3.6, ridge=5.6, depth=24, up=[], z1=3.0, sb=0,
  gf=[("win", .12, "c3"), ("win", .3, "c3"), ("door", .52, "#39424a", {"w": 1.7, "glazed": .7}), ("win", .82, "c4")], extra=w7_club)

GROUP = "w8"       # ---------------------------------- west, s 1597 to 1657: the new flats, one outline
FL = (1543.3, 1746.1)
BUFF, SEAM = K("#c9ab70"), "#41464c"
def strip(F, c, w, z0, ev, rows, top=1.5):
    """A run of dark standing-seam cladding up the wall into a small gabled dormer, its windows one over the other."""
    F.box(SEAM, c - w / 2, c + w / 2, z0, ev + .5, .1, 1.0, "FLR", always=True)
    F.f(SEAM, [(c - w / 2, -.1, ev + .5), (c + w / 2, -.1, ev + .5), (c, -.1, ev + top)])
    for s in (-1, 1):
        q = [(c, -.25, ev + top + .05), (c, 3.0, ev + top + .05), (c + s * (w / 2 + .15), 3.0, ev + .42), (c + s * (w / 2 + .15), -.25, ev + .42)]
        F.f("#565b61", q[::-1] if s < 0 else q)
    if not T.FAR:
        for i in range(1, 5):
            x = c - w / 2 + w * i / 5
            F.rect("#565b61", x - .012, x + .012, z0, ev + .5, -.115)
    for z in rows:
        F.rect("#25282b", c - w / 2 + .2, c + w / 2 - .2, z, z + 1.7, -.12)
        F.rect((P + "glass", "#ffb060" if (z + c) % 3 < 1 else "#000000"), c - w / 2 + .28, c + w / 2 - .28, z + .08, z + 1.62, -.135)
        F.rect("#25282b", c - .03, c + .03, z, z + 1.7, -.145)
def vwin(F, x, w, z0, z1, frame="#33373b"):
    """A tall grey window strip over both floors."""
    F.rect(frame, x - w / 2, x + w / 2, z0, z1, -.03)
    n = 3
    for i in range(n):
        a, b = z0 + (z1 - z0) * i / n + .07, z0 + (z1 - z0) * (i + 1) / n - .07
        F.rect((P + "glass", "#ffb060" if (i + int(x)) % 4 == 0 else "#000000") if i != 1 else "#565b61", x - w / 2 + .08, x + w / 2 - .08, a, b, -.045)


def low_y(ring):
    """Pavement height at the first two corners, and how far the walls go down."""
    y = max(ground(*ring[0]), ground(*ring[1])) + .12
    T.BASE = min(-.9, min(ground(*q) for q in ring) - y - .25)
    return y


FLATS_LOW = B("#4a4644")
FKW = dict(roof=S("#555a60"), frame="#33373b", sill="#33373b", sb=0)


# From the lane (low s) up the street, as the survey gives it from the other end: round turret, three-storey block, white
# and dark brick link, small dark gables, gable half white half buff, white part, big dark gable, plain buff block.
def flat_a(ring, y):
    # north block along the street, 3 storeys
    r1 = [(1546.5, 1732.4), (1550.3, 1743.7), (1543.3, 1746.1), (1539.4, 1734.8)]
    y = low_y(r1)
    F = T.house(r1, (r1[0], r1[1]), y, wall=BUFF, gwall=FLATS_LOW, eaves=8.2, ridge=10.4, st=3, up=[(.5, "c2")], up2=[(.5, "c2")], gf=[("win", .5, "c2")], plinth=None, **FKW)
    for t in (.22, .78):
        strip(F, F.W * t, 2.0, 2.9, 8.2, (3.5, 6.2))
        F.rect((P + "glass", "#000000"), F.W * t - .7, F.W * t + .7, .6, 2.2, -.03)
    # wing down the lane: not described, so plain buff over the dark base
    wing = [(1540.7, 1729.9), (1540.3, 1737.3), (1525.3, 1742.4), (1521.6, 1756.2), (1514.6, 1754.3), (1519.2, 1737.1)]
    T.REAR = None
    low = min(ground(*q) for q in wing) - .25
    T.body(BUFF, wing, y + 2.8, y + 7.6, cap=G("#5c5d5e"))
    T.body(FLATS_LOW, wing, min(low, y - .9), y + 2.8)
    G2 = T.Frame((1540.7, 1729.9), (1519.2, 1737.1), (1525, 1741), y)
    for i in range(7):
        for z in (.7, 3.5, 5.9):
            x = G2.W * (i + .5) / 7
            G2.rect("#33373b", x - .6, x + .6, z, z + 1.4, -.03)
            G2.rect((P + "glass", "#ffb060" if (i * 3 + z) % 4 < 1 else "#000000"), x - .52, x + .52, z + .08, z + 1.32, -.045)
    # round corner turret with a conical roof
    c = F.loc((1543.3, 1733.4))
    R3 = 3.05
    F.cyl(FLATS_LOW, c[0], c[1], T.BASE, .5, R3, n=16, cap=False, always=True)
    F.cyl(BUFF, c[0], c[1], .5, 8.6, R3, n=16, cap=False, always=True)
    for z in (.8, 3.4, 6.0):
        F.cyl("#25282b", c[0], c[1], z, z + 2.1, R3 + .03, n=16, cap=False, always=True)
        F.cyl((P + "glass", "#ffb060" if z == 3.4 else "#000000"), c[0], c[1], z + .1, z + 2.0, R3 + .05, n=16, cap=False)
        if not T.FAR:
            for i in range(16):
                a = math.pi * 2 * i / 16
                F.cyl("#25282b", c[0] + (R3 + .06) * math.cos(a), c[1] + (R3 + .06) * math.sin(a), z, z + 2.1, .05, n=4, cap=False)
    F.cyl("#565b61", c[0], c[1], 8.6, 12.4, R3 + .35, .02, n=16, always=True)
    F.cyl("#33373b", c[0], c[1], 12.2, 13.6, .06, .02, n=5, always=True)
    # the link on the block's upper side: white render over dark brick, flat roof, set back a little
    lk = [L_OUT[0], L_OUT[1], L_OUT[2], L_OUT[3]]
    T.REAR = F.dn
    lo = min(ground(*q) for q in lk) - .25
    T.body(R("#e6e5df"), lk, y + 2.9, y + 7.7, cap=G("#5c5d5e"))
    T.body(FLATS_LOW, lk, min(lo, y - .9), y + 2.9)
    K_ = T.Frame(lk[0], lk[1], lk[2], y)
    vwin(K_, K_.W / 2, 1.2, 3.4, 7.2)
    K_.rect("#33373b", K_.W / 2 - .6, K_.W / 2 + .6, .05, 2.4, -.03)
    K_.rect((P + "glass", "#ffb060"), K_.W / 2 - .48, K_.W / 2 + .48, .9, 2.28, -.045)
    K_.box("#565b61", 0, K_.W, 7.6, 7.78, .08, 0, "FTB", always=True)
    return y + 10.4


_p = lambda a, b, d: (a[0] + (b[0] - a[0]) * d / math.dist(a, b), a[1] + (b[1] - a[1]) * d / math.dist(a, b))
S0, S1, S2, S3 = (1550.0, 1743.8), (1555.2, 1759.3), (1544.1, 1763.0), (1538.9, 1747.6)      # the long southern block, 16.3 m
M0, M1 = _p(S0, S1, 3.1), _p(S3, S2, 3.1)
L_OUT = (_p(S0, S3, .7), _p(M0, M1, .7), M1, S3)


def flat_b(ring, y0):
    r2 = [M0, S1, S2, M1]
    F = T.house(r2, (r2[0], r2[1]), low_y(r2), wall=BUFF, gwall=BUFF, eaves=5.6, ridge=8.6, depth=11.6, up=[(.8, "c1")], gf=[("door", .575, "#33373b", {"glazed": .6, "w": 1.0}), ("win", .8, "c1")], **FKW)
    # left (up the street): the wide gable, half white render, half buff brick; then the small dark gables
    c, hw = 3.55, 3.3
    slab(F, c, hw, 2.8, (R("#e6e5df"), BUFF), 5.45, 8.6, 5.8, z0=T.BASE)
    for z in (.5, 3.2):
        for x in (c - hw * .5, c + hw * .5):
            F.rect("#33373b", x - .55, x + .55, z, z + 1.9, -.14)
            F.rect((P + "glass", "#ffb060" if (x + z) % 3 < 1 else "#000000"), x - .47, x + .47, z + .08, z + 1.82, -.155)
    for x in (9.3, 12.15):
        strip(F, x, 1.9, -.4, 5.6, (.5, 3.3))
    # the bend: a white part with grey window strips
    r3b = [(1556.5, 1758.9), (1558.8, 1765.6), (1553.1, 1770.3), (1546.4, 1769.8), (1544.1, 1763.0)]
    F = T.house(r3b, (r3b[0], r3b[1]), low_y(r3b), wall=R("#e6e5df"), gwall=R("#e6e5df"), eaves=5.6, ridge=7.8, depth=6, up=[], gf=[], **FKW)
    for t in (.2, .5, .8):
        vwin(F, F.W * t, 1.0, .45, 5.1)
    # then the big dark boarded gable, and last the plain buff block
    r3 = [(1558.8, 1765.6), (1566.4, 1774.6), (1560.7, 1779.3), (1553.1, 1770.3)]
    F = T.house(r3, (r3[0], r3[1]), low_y(r3), wall=BUFF, gwall=BUFF, eaves=5.6, ridge=8.6, up=[(.06, "c1"), (.94, "c1")], gf=[("win", .06, "c1"), ("win", .94, "c1")], **FKW)
    c, hw = F.W / 2, 3.9
    slab(F, c, hw, 2.85, (SEAM, SEAM), 5.45, 8.6, 3.7, z0=T.BASE)
    for i in range(1, 14) if not T.FAR else ():
        x = c - hw + 2 * hw * i / 14
        F.rect("#565b61", x - .012, x + .012, T.BASE, 5.45 + 2.85 * (1 - abs(x - c) / hw) - .05, -.128)
    for z in (.5, 3.2):
        for x in (c - 2.2, c, c + 2.2):
            F.rect("#7d8388", x - .6, x + .6, z, z + 1.8, -.14)
            F.rect((P + "glass", "#ffb060" if (x + z) % 3 < 1 else "#000000"), x - .5, x + .5, z + .1, z + 1.7, -.155)
    r4 = [(1569.1, 1776.1), (1575.3, 1783.5), (1570.0, 1788.0), (1563.6, 1780.4)]
    F = T.house(r4, (r4[0], r4[1]), low_y(r4), wall=BUFF, gwall=BUFF, eaves=5.6, ridge=8.2, up=[(.2, "c2"), (.5, "c1"), (.8, "c2")], gf=[("win", .2, "c2"), ("door", .5, "#33373b", {"glazed": .6}), ("win", .8, "c2")], **FKW)
    T.REAR = None
    for r in ([(1565.8, 1775.1), (1567.6, 1777.3), (1563.6, 1780.4), (1561.9, 1778.4)], [(1553.1, 1770.3), (1555.7, 1773.3), (1552.5, 1776.0), (1551.4, 1780.0), (1541.7, 1777.5), (1543.7, 1770.1), (1546.4, 1769.8)]):
        v = low_y(r)
        T.body(BUFF, r, v + T.BASE, v + 5.4, cap=G("#5c5d5e"))
    return y0 + 8.6


h(FL, "new flats, north part: 3 storeys, buff-yellow brick on a dark grey brick base, standing-seam strips running up into gabled dormers, round corner turret with a conical grey metal roof and finial; on its upper side a white rendered and dark brick link (wing down the lane unseen, plain)", SEEN, custom=flat_a, side_s=1605)
h(FL, "new flats, south part, 2 to 2.5 storeys: small dark gables, wide gable half white render and half buff brick, white part with grey window strips, big dark boarded gable, plain buff block, slate-grey roofs", SEEN, custom=flat_b, sub=1, side_s=1632)


# ---------------------------------------------------------------- things that are not houses
def on(s, side, off, w):
    """A frame whose wall runs along the street, facing it, `off` metres from the kerb."""
    off += kerb(s, side)
    a, b = pt(s - w / 2, off, side), pt(s + w / 2, off, side)
    return T.Frame(a, b, pt(s, off + 4, side), max(ground(*a), ground(*b)) + .1)


def bollards(side, ss, off=.5, col="#1c1d1f", band="#d9d6c8"):
    if T.FAR:
        return
    for s in ss:
        F = on(s, side, off, .4)
        F.cyl(col, .2, 0, -.2, .98, .075, .065, 7)
        F.cyl(band, .2, 0, .78, .86, .078, .078, 7, cap=False)
        T.solid_box(F, .125, .275, .075, .075, .98)


def shelter(s, side, off, w, col, d=1.2):
    F = on(s, side, off, w)
    F.box(col, 0, F.W, 2.25, 2.4, .1, d + .1, "FKLRTB", always=True)
    for x in (.02, F.W - .1):
        for y in (0, d):
            F.box(col, x, x + .08, -.2, 2.25, -y, y + .08, "FKLR", always=True)
    if not T.FAR:
        for pts in ([(F.W, d + .04, .3), (0, d + .04, .3), (0, d + .04, 2.2), (F.W, d + .04, 2.2)], [(0, d + .03, .3), (F.W, d + .03, .3), (F.W, d + .03, 2.2), (0, d + .03, 2.2)]):
            F.f(P + "clear", pts)
        F.box(col, .4, F.W - .4, .45, .52, -d + .35, d - .05, "FKLRTB")


def rail(s0, s1, side, off=.35, col="#8a8e91"):
    """Steel guard rail along the kerb."""
    if T.FAR:
        return
    n = max(1, round((s1 - s0) / 2.0))
    for i in range(n):
        F = on(s0 + (s1 - s0) * (i + .5) / n, side, off, (s1 - s0) / n)
        F.box(col, 0, .06, -.2, 1.05, 0, .06, "FKLRT")
        for z in (.18, .99):
            F.box(col, 0, F.W, z, z + .05, 0, .05, "FKTB")
        for j in range(1, 12):
            x = F.W * j / 12
            F.rect(col, x - .01, x + .01, .2, 1.0, 0)
            F.f(col, [(x + .01, .001, .2), (x - .01, .001, .2), (x - .01, .001, 1.0), (x + .01, .001, 1.0)])
        T.solid_line(F, ((0, 0), (F.W, 0)), 1.05)


def park_edge(pts, ht=.75):
    """Low brick wall with brick piers and dark green railings."""
    for a, b in zip(pts, pts[1:]):
        gwall(a, b, ht, B("#7a4a3a"), "#a08a78", .24, step=3.0, piers=B("#7a4a3a"))
        if T.FAR:
            continue
        n = max(1, int(math.dist(a, b) / 3.0 + .5))
        for i in range(n):
            p, q = [(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) for j in (i, i + 1)]
            F = T.Frame(p, q, (p[0] - (q[1] - p[1]), p[1] + (q[0] - p[0])), (ground(*p) + ground(*q)) / 2)
            F.box(B("#7a4a3a"), -.02, .45, ht, 1.8, .06, .3, "FKLRT")
            for z in (ht + .15, 1.62):
                F.box("#22382c", .45, F.W, z, z + .04, -.1, .14, "FKTB")
            T.solid_line(F, ((0, .12), (F.W, .12)), 1.7)
            m = int((F.W - .45) / .16)
            for j in range(m):
                x = .5 + (F.W - .55) * j / m
                F.rect("#22382c", x, x + .02, ht + .08, 1.7, .11)
                F.f("#22382c", [(x + .02, .112, ht + .08), (x, .112, ht + .08), (x, .112, 1.7), (x + .02, .112, 1.7)])


def bush(s, side, off, r, col="#4a6b35"):
    F = on(s, side, off, 1.0)
    if T.FAR:
        F.cyl(col, .5, 0, 0, r * 1.7, r * .9, r * .5, 6, always=True)
    else:
        ball(F, .5, 0, r * .8, r, col)


def hoarding(s, side, off, w):
    """An empty poster board in a grey frame."""
    F = on(s, side, off, w)
    F.box("#6d7277", 0, F.W, 1.7, 4.9, 0, .2, "FKLRTB", always=True)
    F.rect("#c9ccc8", .15, F.W - .15, 1.85, 4.75, -.02)
    for x in (.6, F.W - .75):
        F.box("#4a4034", x, x + .15, -.6, 1.7, .0, .15, "FKLR", always=True)


def line(s0, s1, side, off, step=6.0):
    n = max(1, int((s1 - s0) / step + .5))
    return [pt(s0 + (s1 - s0) * i / n, off + kerb(s0 + (s1 - s0) * i / n, side), side) for i in range(n + 1)]


def props(g):
    if g == "e1":
        shelter(1174, "E", .75, 3.4, "#5f7690", .75)
        bollards("E", [1189, 1192, 1195, 1198, 1204, 1208], .45, "#1c1d1f", "#a92f2c")
    elif g == "e5":
        park_edge(PARK)
    elif g == "e6":
        # low wall, shrubs and two clipped conifers in front of the municipal block; a gap at the path in the middle
        for a, b in ((1457, 1477.5), (1480.5, 1487)):
            q = line(a, b, "E", 3.4)
            for u, v in zip(q, q[1:]):
                gwall(u, v, .8, B("#6e5040"), "#a08a78", .24)
        for i, s in enumerate((1459, 1462.5, 1466, 1469.5, 1473, 1484)):
            bush(s, "E", 4.8, .75 + .1 * (i % 2), "#4a6b35" if i % 2 else "#56783c")
        for s in (1476, 1482):
            F = on(s, "E", 5.0, 1.0)
            F.cyl("#35522f", .5, 0, -.2, 3.0, .75, .12, 8, always=True)
        shelter(1462, "E", .75, 3.6, "#232425", 1.0)
    elif g == "e8":
        bollards("E", [1639.6, 1641.0], .6, "#5a3d2c")
    elif g == "e9":
        if not T.FAR:       # low yellow hoops at the pavement
            for s in (1676, 1679.5, 1688.5):
                F = on(s, "E", 2.4, 1.8)
                for x in (0, F.W - .07):
                    F.box("#f0c419", x, x + .07, -.2, .6, 0, .07, "FKLR")
                F.box("#f0c419", 0, F.W, .55, .62, 0, .07, "FKLRTB")
    elif g == "w3":
        bush(1346, "W", 2.6, .6)
    elif g == "w5":
        rail(1416, 1438.1, "W")      # open where people cross with the signals
        rail(1440.7, 1444, "W")
    elif g == "w8":
        shelter(1624, "W", .6, 4.0, "#5b2028", 1.1)
        bollards("W", [1592.6, 1594.4], 2.6)
        if not T.FAR:       # black railings with openings at the doors, young trees in the paving
            for a, b in ((1601, 1612.8), (1615.8, 1619.2), (1622.2, 1628), (1629.5, 1640), (1641.5, 1650.4)):
                F = on((a + b) / 2, "W", 4.0, b - a)
                for z in (.12, .98):
                    F.box("#1b1c1e", 0, F.W, z, z + .04, 0, .04, "FKTB")
                T.solid_line(F, ((0, 0), (F.W, 0)), 1.05)
                for j in range(int(F.W / .14) + 1):
                    F.box("#1b1c1e", j * .14, j * .14 + .016, .0, 1.05, 0, .016, "FKLR")
            for s in (1603, 1616.5, 1631, 1645):
                F = on(s, "W", 4.6, 1.0)
                F.cyl("#5a4a38", .5, 0, -.2, 2.6, .05, .03, 6, cap=False)
                ball(F, .5, 0, 3.0, .7, "#5f8240")
        # wide paved corner at the junction: rendered garden wall with a dark red gate, dark fence, three empty boards
        for a, b, hh, m in ((1659, 1664, 1.6, R("#d5cfc0")), (1665.2, 1667, 1.6, R("#d5cfc0")), (1667, 1686, 2.0, W("#4a3a2e"))):
            q = line(a, b, "W", 7.0, 3.0)
            for u, v in zip(q, q[1:]):
                gwall(u, v, hh, m, "#8f8878" if hh < 2 else "#3a2e26", .12)
        F = on(1664.6, "W", 7.05, 1.2)
        F.box("#6e2b29", 0, F.W, -.3, 1.7, 0, .06, "FKLRT", always=True)
        for s in (1670, 1676.5, 1683):
            hoarding(s, "W", 7.6, 5.6)
        if not T.FAR:
            F = on(1675, "W", 4.6, 1.8)
            F.box("#33302c", 0, F.W, .38, .46, 0, .45, "FKLRTB")
            for x in (.15, F.W - .25):
                F.box("#33302c", x, x + .1, -.2, .38, -.05, .4, "FKLR")
            for s in (1670.5, 1679.5):
                F = on(s, "W", 4.6, .9)
                F.box("#8c2a28", 0, F.W, -.2, .75, 0, .9, "FKLRT")
                ball(F, F.W / 2, .45, 1.0, .45, "#4a6b35")


# park wall behind the footway, from the junction round to the entrance path
PARK = [(1508.6, 1524.0), (1510.8, 1530.0), (1512.6, 1535.0)]

# ---------------------------------------------------------------- footways the map does not give this street
# (side, from s, to s, how far to pave where no wall is met, how far to look for a wall, surface behind the footway)
YARD, BLOCK, TAR = "#8f8a80", "#b3a386", "#4c4d4f"
FOOT = [("E", 1156, 1209, 2.05, 6, YARD), ("E", 1209, 1380, 2.05, 6, YARD), ("E", 1450.5, 1487.5, 2.05, 3.2, YARD), ("E", 1494, 1529, 2.05, 8, YARD), ("E", 1534, 1642, 2.05, 6, YARD),
        ("E", 1645.5, 1669, 2.05, 6, YARD), ("E", 1669, 1696, 2.05, 17, TAR), ("E", 1696, 1733, 2.05, 15, YARD),
        ("W", 1193, 1277, 2.05, 7, YARD), ("W", 1287, 1386, 2.05, 7, YARD), ("W", 1386, 1463, 2.05, 8, YARD), ("W", 1469, 1533.5, 2.05, 7, YARD), ("W", 1538.5, 1588, 2.05, 7, YARD), ("W", 1597, 1659, 2.05, 9, BLOCK),
        ("W", 1659, 1687, 6.9, 6.9, BLOCK)]        # the last is the wide paved corner by the A2
LIFT = .09
FOOTPTS = []


def footway():
    gone = {tuple(i["p0"]) for i in INFO} | {(1558.0, 1751.4), (1622.1, 1817.8)}      # outlines replaced, some cut back
    rings = [i["ring"] for i in INFO] + [b[2] for b in BLD if b[0] not in gone]
    walk = (P + "asphalt", "#958e83")
    # the highest ground within half a metre, so that no grass stands through between the stations
    top = lambda q: max(ground(q[0] + x, q[1] + z) for x, z in ((0, 0), (.45, 0), (-.45, 0), (0, .45), (0, -.45))) + LIFT
    for side, s0, s1, wide, look, back in FOOT:
        n = max(1, round((s1 - s0) / 1.25))
        st = []
        for i in range(n + 1):
            s = s0 + (s1 - s0) * i / n
            k, hit, d = kerb(s, side) + .02, None, .3
            while d < look:
                q = pt(s, k + d, side)
                if d > .6 and clear(q) < .05:       # another road
                    break
                if any(inside(q, r) for r in rings):
                    hit = d + .65           # on under the wall: bays stand up to 0.55 m in front of it
                    break
                d += .1
            st.append([s, k, hit, min(d, wide)])
        for i, a in enumerate(st):                 # a gap between two houses is paved as far as they are
            if a[2] is None and a[3] >= wide - .01:
                l = next((st[j][2] for j in range(i - 1, max(-1, i - 4), -1) if st[j][2]), None)
                r = next((st[j][2] for j in range(i + 1, min(n + 1, i + 4)) if st[j][2]), None)
                if l and r:
                    a[3] = max(a[3], min(l, r))
        for a, b in zip(st, st[1:]):
            oa, ob = a[2] or a[3], b[2] or b[3]
            if abs(a[1] - b[1]) > .7 or min(oa, ob) < .35 or clear(pt((a[0] + b[0]) / 2, max(a[1], b[1]) + .3, side)) < 0:
                continue                           # the mouth of a side street
            if abs(oa - ob) > 2.5:
                oa = ob = min(oa, ob)
            m = max(1, math.ceil((max(oa, ob) - 2.05) / 1.4)) if max(oa, ob) > 2.3 else 0
            da, db = ([0, .15, .7, 1.35, min(2.05, o)] + [min(2.05, o) + (o - min(2.05, o)) * (j + 1) / m for j in range(m)] if o > 1.4 else [0, .15, .5 * o, .75 * o, o] + [o] * m for o in (oa, ob))
            A = [pt(a[0], a[1] + d, side) for d in da]
            B_ = [pt(b[0], b[1] + d, side) for d in db]
            FOOTPTS.extend(A)
            for j in range(len(A) - 1):
                f = [T.wpt(*A[j], top(A[j])), T.wpt(*A[j + 1], top(A[j + 1])), T.wpt(*B_[j + 1], top(B_[j + 1])), T.wpt(*B_[j], top(B_[j]))]
                T.face("#97948a" if j == 0 else (walk if j < 4 or wide > 3 else (P + "asphalt", back)), f if side == "W" else f[::-1])
            f = [T.wpt(*A[0], top(A[0]) - .3), T.wpt(*A[0], top(A[0])), T.wpt(*B_[0], top(B_[0])), T.wpt(*B_[0], top(B_[0]) - .3)]
            T.face("#97948a", f if side == "W" else f[::-1])
    # round the corners: from the side walls of the corner houses out to the side street's pavement or kerb
    for i in INFO:
        if tuple(i["p0"]) not in CORNERS:
            continue
        r = T._ccw([tuple(q) for q in i["ring"]])
        for a, b in zip(r, r[1:] + r[:1]):
            L = math.dist(a, b)
            if L < 1.2:
                continue
            u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            o = (-u[1], u[0])
            m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            if inside((m[0] + o[0] * .2, m[1] + o[1] * .2), r):
                o = (-o[0], -o[1])
            c = near(m)
            if i["p0"] not in ((1637.7, 1816.7), (1625.7, 1825.6)) and (o[0] * (c[1][0] - m[0]) + o[1] * (c[1][1] - m[1])) / c[0] > .6:
                continue                       # the street front has its footway already
            k = max(1, round(L / 1.2))
            rows = []
            for j in range(k + 1):
                p = (a[0] + (b[0] - a[0]) * j / k, a[1] + (b[1] - a[1]) * j / k)
                d, ok = .1, False
                while d < 5:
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
                for t in range(4):
                    g_ = [(v[0] + o[0] * w * x, v[1] + o[1] * w * x) for v, w, x in ((p, d, t / 4), (q, e, t / 4), (q, e, t / 4 + .25), (p, d, t / 4 + .25))]
                    f = [T.wpt(*v, top(v) - .015) for v in g_]
                    up_ = (f[1][0] - f[0][0]) * (f[2][1] - f[0][1]) - (f[1][1] - f[0][1]) * (f[2][0] - f[0][0]) > 0
                    T.face(walk, f if up_ else f[::-1])


CORNERS = ((1637.7, 1816.7), (1625.7, 1825.6), (1485.5, 1471.0), (1542.4, 1672.5), (1538.0, 1650.3), (1568.5, 1751.0), (1589.3, 1763.8),
           (1365.1, 1388.1), (1413.7, 1438.1), (1423.5, 1452.4), (1525.1, 1659.4), (1531.8, 1674.0), (1501.1, 1600.5), (1512.3, 1607.9))


def main():
    groups = []
    for r in ROWS:
        if r[0] not in groups:
            groups.append(r[0])
    data = {}
    for g in groups:
        rows = [r for r in ROWS if r[0] == g]
        for far in (False, True):
            T.FAR = far
            if not far:
                pts = [q for r in rows for q in find(r[1], r[4])[2]]
                o = (round(sum(p[0] for p in pts) / len(pts)), round(sum(p[1] for p in pts) / len(pts)))
            T.reset(o)
            WALLS.clear()
            infos = [build_row(r) for r in rows]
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
    T.reset((1500, 1560))
    footway()
    n, surf = T.write(os.path.join(OUT, NAME + "_foot.glb"), "foot")
    print("footways: %d triangles" % n)
    data["foot"] = {"origin": (1500, 1560), "near": n}
    json.dump({"groups": data, "houses": INFO}, open(os.path.join(HERE, NAME + ".json"), "w", newline="\n"), indent=0)
    write_gd(data)
    print("%d buildings: %d seen, %d part, %d unseen; largest %s" % (len(INFO), *[sum(i["seen"] == k for i in INFO) for k in ("seen", "part", "unseen")], sorted([(i["tris"], i["look"][:30]) for i in INFO])[-4:]))
    print("cut back:", [(i["side"], i["s"], i["moved"]) for i in INFO if i["moved"]])
    print("walls nearer the kerb than 1 m:", [(i["side"], i["s"], i["clear"]) for i in INFO if i["clear"] < 1])


def write_gd(data):
    """scripts/lm_sv_canterbury_top.gd = lm_sv_canterbury_top.src.gd plus the tables."""
    j = lambda v: json.dumps(v, ensure_ascii=False)
    out = ["## First points of the mapped outlines these models replace.", "const SKIP: Array[Vector2] = ["]
    done = set()
    for i in INFO:
        if i["p0"] not in done:
            done.add(i["p0"])
            out.append("\tVector2(%s, %s),    # s %d %s" % (*i["p0"], i["s"], i["side"]))
    out.append("\tVector2(1558.0, 1751.4),    # bus shelter, rebuilt as a shelter")
    out.append("\tVector2(1622.1, 1817.8),    # sliver of the Watling Street corner that lies on the carriageway")
    out += ["]", "", "# Written by tools/blender/lm_sv_canterbury_top.py: origin, tile, lettering, outlines and walls for collision.", "const DATA := {"]
    for g, d in data.items():
        o = d["origin"]
        out.append('\t"%s": {"origin": Vector2(%s, %s), "tile": "%d_%d",' % (g, o[0], o[1], o[0] // 1000, o[1] // 1000))
        for k, rows in (("signs", d.get("signs", [])),
                        ("rings", [[round(min(i["y"] - 1.0, i["base"]), 2), i["top"], *[c for q in i["ring"] for c in (round(q[0], 2), round(q[1], 2))]] for i in INFO if i["group"] == g and not (i["sub"] and i["look"].startswith("new flats"))]),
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
