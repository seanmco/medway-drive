# East half of the old High Street between Rochester and Chatham (lm_sv_banks2.gd): both sides from the church centre at
# x -1154 to the bend at x -572, on the mapped outlines. Front heights are read from the Environment Agency LIDAR;
# storeys, colours and details were judged by eye from street pictures, which were only looked at. Shops carry trade
# words or invented names.
#   blender-launcher.exe --background --python sv_banks2.py -- [group ...]
# Writes assets/models/s2_<group>.glb and _far.glb, s2_solid.glb (collision only), sv_banks2.json and sv_banks2.log.
import sys, os, math, json, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s2_kit as K
from s2_kit import Op, Frame

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
G = json.load(open(os.path.join(HERE, "s2_ground.json")))
SURF = json.load(open(os.path.join(HERE, "s2_surf.json")))    # what the game draws there (tools/s2_surf.gd)
HALF = 3.25            # half the carriageway, as TileBuilder.ROAD gives it
CLEAR = 4.0            # no wall stands nearer to the road's centre line than this (the live game's lane cut)
SOLID = []             # collision: [kind, ...] pieces in game coordinates
SKIPPED = []           # first points of the outlines replaced
FRONTS = []            # the new street fronts, for the paving to run up to


def terr(x, z):
    i, j = (x - G["x0"]) / G["step"], (z - G["z0"]) / G["step"]
    a, b = int(math.floor(i)), int(math.floor(j))
    a, b = min(max(a, 0), len(G["rows"][0]) - 2), min(max(b, 0), len(G["rows"]) - 2)
    u, v, r = i - a, j - b, G["rows"]
    return (r[b][a] * (1 - u) + r[b][a + 1] * u) * (1 - v) + (r[b + 1][a] * (1 - u) + r[b + 1][a + 1] * u) * v


def surf(x, z, more=0.5):
    """the highest ground, pavement or footway the game itself draws within `more` metres of a point"""
    i0, i1 = math.ceil((x - more - SURF["x0"]) * 2), math.floor((x + more - SURF["x0"]) * 2)
    j0, j1 = math.ceil((z - more - SURF["z0"]) * 2), math.floor((z + more - SURF["z0"]) * 2)
    r = SURF["rows"]
    v = [r[j][i] for j in range(max(j0, 0), min(j1, len(r) - 1) + 1) for i in range(max(i0, 0), min(i1, len(r[0]) - 1) + 1)]
    return max(v + [-9900]) / 100.0


# ------------------------------------------------------------------ the map: outlines and streets
RINGS, ROAD, SIDE, FOOT = {}, [], [], []
BLD = []
for key in ("-2_0", "-1_0"):
    for f in json.load(open(os.path.join(ROOT, "data", "tiles", "t_%s.json" % key), encoding="utf-8")):
        if "p" not in f or not f["p"]:
            continue
        p = [(f["p"][i] / 10.0, f["p"][i + 1] / 10.0) for i in range(0, len(f["p"]), 2)]
        cx, cz = sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p)
        t = f["t"]
        if "building" in t:
            if -1185 < cx < -545 and 625 < cz < 815:
                BLD.append((p[:-1] if p[0] == p[-1] else p, t))
        elif "highway" in t and len(p) > 1:
            if t.get("name") == "High Street" and t["highway"] == "unclassified":
                e = [v / 10.0 for v in f["e"]]
                if p[0][0] > p[-1][0]:
                    p, e = p[::-1], e[::-1]
                ROAD += [(p[i], p[i + 1], e[i], e[i + 1]) for i in range(len(p) - 1) if p[i][0] > -1200 and p[i][0] < -560]
            elif t["highway"] == "footway" and t.get("name") == "High Street" and f.get("e") and any(-1110 < q[0] < -560 for q in p):
                FOOT += [(p[i], p[i + 1], f["e"][i] / 10.0, f["e"][i + 1] / 10.0) for i in range(len(p) - 1)]
            elif t["highway"] in ("service", "residential", "unclassified", "tertiary") and t.get("name") != "St Margaret's Banks" and any(-1200 < q[0] < -550 and 640 < q[1] < 810 for q in p):
                w = 1.6 if t.get("service") in ("driveway", "parking_aisle") else (2.0 if t["highway"] == "service" else 3.25)
                SIDE += [(p[i], p[i + 1], w) for i in range(len(p) - 1)]
ROAD.sort(key=lambda s: s[0][0])


def seg_near(q, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((q[0] - a[0]) * dx + (q[1] - a[1]) * dz) / (dx * dx + dz * dz or 1e-9)))
    p = (a[0] + dx * t, a[1] + dz * t)
    return math.hypot(q[0] - p[0], q[1] - p[1]), p, t


def road_at(q):
    """distance to the High Street's centre line, the point on it, the road height there"""
    return min(((d, p, s[2] + (s[3] - s[2]) * t) for s in ROAD for d, p, t in [seg_near(q, s[0], s[1])]), key=lambda r: r[0])


def in_side(q, more=0.0):
    return any(seg_near(q, a, b)[0] < w + more for a, b, w in SIDE)


def ground(x, z):
    """the paving's height at a point beside the High Street"""
    d, p, e = road_at((x, z))
    pave, s = e + 0.145, surf(x, z)
    if d < 3.9:
        return pave
    if s < -50:
        s = terr(x, z)
    if d < 5.3:                              # rising from the kerb to whatever the map lays behind it
        return max(pave, min(s + 0.03, pave + (d - 3.5) * 0.3))
    return max(pave, s + 0.03) if d < 14 else s + 0.04

def clip(ring, F, D, keep):
    """the part of an outline nearer to the front than D (keep = 1) or beyond it (keep = -1)"""
    out = []
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        ya, yb = (F.loc(a)[1] - D) * keep, (F.loc(b)[1] - D) * keep
        if ya <= 0:
            out.append(a)
        if (ya < 0 < yb) or (yb < 0 < ya):
            t = ya / (ya - yb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def area(ring):
    return sum(ring[i][0] * ring[(i + 1) % len(ring)][1] - ring[(i + 1) % len(ring)][0] * ring[i][1] for i in range(len(ring))) / 2


def chain(ring):
    """indices of the outline's corners along its street front, in ring order"""
    n = len(ring)
    s = 1 if area(ring) > 0 else -1
    es = []
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L < 0.7:
            continue
        nx, nz = s * (b[1] - a[1]) / L, -s * (b[0] - a[0]) / L
        m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        d, p, e = road_at(m)
        if ((p[0] - m[0]) * nx + (p[1] - m[1]) * nz) / max(d, 0.1) > 0.75:
            es.append((i, d))
    lo = min(d for _, d in es)
    on = [i for i, d in es if d < lo + 1.6]
    st = [i for i in on if (i - 1) % n not in on][0]
    out = [st]
    while out[-1] in on:
        out.append((out[-1] + 1) % n)
    return out


def along(pts, t):
    L = [math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts, pts[1:])]
    s = t * sum(L)
    for i, l in enumerate(L):
        if s <= l + 1e-6 or i == len(L) - 1:
            u = s / l
            return (pts[i][0] + (pts[i + 1][0] - pts[i][0]) * u, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * u)
        s -= l


def off_lane(q, room=1.75):
    """a corner moved out of a side street or driveway that the map runs along the wall (the live game cuts these lanes out)"""
    for _ in range(3):
        d, p = min(seg_near(q, a, b)[:2] for a, b, w in SIDE)
        if d >= room or d < 0.05:
            break
        q = (round(p[0] + (q[0] - p[0]) * room / d, 3), round(p[1] + (q[1] - p[1]) * room / d, 3))
    return q


# the passage beside Central Wharf is mapped 1.7 m wide and is about 3 m in the pictures: both its walls stand back
WIDER = {(-951.2, 748.2): (-950.8, 748.2), (-950.5, 741.7): (-949.9, 741.7), (-952.5, 746.7): (-954.0, 746.5), (-951.2, 737.1): (-951.6, 737.1)}


class B:
    """A building on mapped outline i. fe: corners of its street front (found by itself if left out); cuts: where the
    front is divided into separate fronts, 0..1 from its left end; D: depth of the front block; H: its height;
    rear: height of what is behind; roof: ("flat",) or (kind, rise, material) standing on H."""

    def __init__(s, i, H, side, rear=None, D=8.5, fe=None, cuts=(), roof=("flat",), y0=None, also=(), low=2.6, back=None, edges=None, clear=CLEAR):
        s.ring = list(BLD[i][0])
        s.i, s.H, s.n0 = i, H, K.tris()
        s.p0 = s.ring[0]
        if not K.FAR:
            SKIPPED.append(s.p0)
        if area(s.ring) < 0:
            s.ring = s.ring[::-1]
        ch = [s.ring.index(tuple(q)) for q in fe] if fe else chain(s.ring)
        n = len(s.ring)
        if fe and (ch[1] - ch[0]) % n > n / 2:
            ch = ch[::-1]
        s.ring = [off_lane(WIDER.get(tuple(q), q)) for q in s.ring]
        pts = [s.ring[c] for c in ch]
        new = []
        for q in pts:                      # set back from the carriageway where the map has them on top of it
            d, p, e = road_at(q)
            if d < clear:
                k = (clear - d) / max(d, 0.3)
                q = (q[0] + (q[0] - p[0]) * k, q[1] + (q[1] - p[1]) * k)
            new.append((round(q[0], 3), round(q[1], 3)))
        inside = (sum(q[0] for q in s.ring) / n, sum(q[1] for q in s.ring) / n)
        K.REAR = None
        m = ((new[0][0] + new[-1][0]) / 2, (new[0][1] + new[-1][1]) / 2)
        s.y0 = ground(*m) if y0 is None else y0
        s.F = Frame(new[0], new[-1], inside, s.y0)
        # the rest of the outline, in order after the front
        rest = []
        c = (ch[-1] + 1) % n
        while c != ch[0]:
            rest.append(s.ring[c])
            c = (c + 1) % n
        if clear > CLEAR:                  # what the map has in front of the set-back front goes back with it
            for j, q in enumerate(rest):
                x, y = s.F.loc(q)[:2]
                if y < 0.3:
                    v = s.F.game(min(max(x, 0.02), s.F.W - 0.02), 0.3, 0)
                    rest[j] = (v[0], v[2])
        flip = s.F.loc(new[0])[0] > s.F.loc(new[-1])[0]
        if flip:
            left = new[::-1]
        else:
            left = new
        ts = [0.0] + list(cuts) + [1.0]
        ps = [left[0]] + [along(left, t) for t in ts[1:-1]] + [left[-1]]
        if not cuts and len(new) > 2:
            f0 = Frame(left[0], left[-1], inside, s.y0)
            ps = left if max(abs(f0.loc(q)[1]) for q in left) > 0.4 else [left[0], left[-1]]
        s.fr = [Frame(a, b, inside, s.y0) for a, b in zip(ps, ps[1:])]
        FRONTS.extend(zip(ps, ps[1:]))
        fr = ps[::-1] if flip else ps
        full = fr + rest
        s.full = full
        skip = list(zip(ps, ps[1:])) + [tuple(map(tuple, e)) for e in also]
        s.also = [Frame(tuple(a), tuple(b), inside, s.y0) for a, b in also]
        fp, rp = clip(full, s.F, D, 1), clip(full, s.F, D, -1)
        s.fp = fp
        s.side = side
        zb = s.y0 - low
        K.body(side, fp, zb, s.y0 + H, skip=skip, cap="s2_flat" if roof[0] == "flat" else None, edges=edges)
        if len(rp) > 2 and abs(area(rp)) > 1.5:
            rh = H * 0.62 if rear is None else rear
            K.body(back or side, rp, zb, s.y0 + rh, cap="s2_flat")
            if not K.FAR:
                SOLID.append(["ring", rp, zb, s.y0 + rh])
        if not K.FAR:
            SOLID.append(["ring", fp, zb, s.y0 + H])
        for a, b in zip(ps, ps[1:]):       # below the pavement line, where the ground falls along the front
            f = Frame(a, b, inside, s.y0)
            f.rect(side, 0, f.W, -low, -0.5)
        if roof[0] != "flat":
            q = sorted(fp, key=lambda p: s.F.loc(p)[1])
            ls = sorted(q, key=lambda p: s.F.loc(p)[0])
            fl, frr = s.F.game(0, 0, 0), s.F.game(s.F.W, 0, 0)
            far = [p for p in fp if s.F.loc(p)[1] > 0.6 * max(s.F.loc(r)[1] for r in fp)]
            bl, br = min(far, key=lambda p: s.F.loc(p)[0]), max(far, key=lambda p: s.F.loc(p)[0])
            s.quad = [(fl[0], fl[2]), (frr[0], frr[2]), br, bl]
            K.roof(roof[2], side, s.quad, s.y0 + H, roof[1], roof[0], over=roof[3] if len(roof) > 3 else 0.12)

    def done(s, name):
        if not K.FAR:
            K.COUNT.append(["%s (outline %d, %s)" % (name, s.i, "%.1f,%.1f" % s.p0), K.tris() - s.n0])


# ------------------------------------------------------------------ fronts

def R(z, h, n=2, w=1.0, xs=None, m=0.0, **k):
    """a row of windows: n of them evenly over the front (m = margin), or at xs (0..1 of the front's width)"""
    k.update(z=z, h=h, n=n, w=w, xs=xs, m=m)
    return k


def poly(F, mat, pts, out, thick=0.06, back=False):
    """an upright plate: pts (x, z) anticlockwise seen from the front"""
    if K.FAR and thick < 0.2:
        return
    F.f(mat, [(x, -out, z) for x, z in pts])
    if back:
        F.f(mat, [(x, -out + thick, z) for x, z in pts[::-1]])
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        F.f(mat, [(b[0], -out, b[1]), (a[0], -out, a[1]), (a[0], -out + thick, a[1]), (b[0], -out + thick, b[1])])


def band(F, mat, x0, x1, z, h, ops=(), out=0.012, y=0.0):
    """a course of another colour laid on the wall, broken by the openings"""
    if K.FAR:
        return
    x = x0
    for a, b in sorted([(o.x0, o.x1) for o in ops if o.z0 < z + h and o.top > z]) + [(x1, x1)]:
        if a - x > 0.02:
            F.rect(mat, x, a, z, z + h, y - out)
        x = max(x, b)


def vous(F, o, w, cols, out=0.02, n=11, foot=0.0):
    """alternating wedge stones round an arched opening"""
    if K.FAR:
        return
    a, b = o.curve(0.0, n), o.curve(w, n)
    f = -out
    for i in range(len(a) - 1):
        c = cols[i % len(cols)]
        F.f(c, [(a[i][0], f, a[i][1]), (b[i][0], f, b[i][1]), (b[i + 1][0], f, b[i + 1][1]), (a[i + 1][0], f, a[i + 1][1])])


def wedge(F, col, o, h=0.28, out=0.02, key=None):
    """a flat arch of rubbed brick or stone over a square opening"""
    if K.FAR:
        return
    F.f(col, [(o.x0 - 0.05, -out, o.z1), (o.x1 + 0.05, -out, o.z1), (o.x1 + 0.17, -out, o.z1 + h), (o.x0 - 0.17, -out, o.z1 + h)])
    if key:
        F.box(key, o.cx - 0.09, o.cx + 0.09, o.z1 - 0.02, o.z1 + h + 0.05, out + 0.04)


def head(F, o, kind, col, k=0.0):
    x0, x1, z = o.x0, o.x1, o.top
    if kind == "lin":
        F.box(col, x0 - 0.1, x1 + 0.1, z, z + 0.2, 0.03 + k)
    elif kind == "wedge":
        wedge(F, col, o)
    elif kind == "key":
        wedge(F, col, o, key="#dcd6c6")
    elif kind == "ear":              # the white painted segmental heads with short drops of the north terrace
        F.arch_band(col, o, 0.24, 0.05, y=-k, foot=False)
        for a in (x0 - 0.24, x1):
            F.box(col, a, a + 0.24, o.z1 - 0.28, o.z1 + 0.02, 0.05 + k)
    elif kind == "arch":
        F.arch_band(col, o, 0.2, 0.03, y=-k, foot=False)
    elif kind == "sur":
        for a in (x0 - 0.15, x1):
            F.box(col, a, a + 0.15, o.z0, o.z1, 0.05 + k)
        if o.arch:
            F.arch_band(col, o, 0.15, 0.05, y=-k, foot=False)
        else:
            F.box(col, x0 - 0.15, x1 + 0.15, z, z + 0.16, 0.06 + k)
    elif kind in ("hood", "ped", "cped"):
        for a in (x0 - 0.16, x1):
            F.box(col, a, a + 0.16, o.z0, z + 0.05, 0.05 + k)
            F.box(col, a - 0.02, a + 0.18, z + 0.02, z + 0.34, 0.17 + k)
        F.box(col, x0 - 0.16, x1 + 0.16, z, z + 0.2, 0.05 + k)
        F.box(col, x0 - 0.28, x1 + 0.28, z + 0.34, z + 0.45, 0.25 + k)
        if kind == "ped":
            poly(F, col, [(x0 - 0.28, z + 0.45), (x1 + 0.28, z + 0.45), (o.cx, z + 0.45 + o.w * 0.3)], 0.2 + k, 0.2)
        elif kind == "cped":
            p = [(o.cx + (o.w / 2 + 0.28) * math.cos(math.pi * t / 8), z + 0.45 + o.w * 0.27 * math.sin(math.pi * t / 8)) for t in range(9)]
            poly(F, col, p, 0.2 + k, 0.2)


def facade(F, wall, H, rows, x0=0.0, x1=None, zb=-0.6, sill="#dedbd0", col="#ecebe4", t=0.14, reveal=None, bands=(), y=0.0):
    """one storeyed front: a wall with its rows of windows; returns the openings"""
    x1 = F.W if x1 is None else x1
    W = x1 - x0
    ops = []
    for r in rows:
        xs = [x0 + W * v for v in r["xs"]] if r["xs"] else [x0 + r["m"] + (W - 2 * r["m"]) * (i + 0.5) / r["n"] for i in range(r["n"])]
        for x in xs:
            w = min(r["w"], W * 0.92)
            ops.append((Op(x, w, r["z"], r["h"], r.get("arch", ""), r.get("rise", 0)), r))
    F.wall(wall, x0, x1, zb, H, [o for o, _ in ops], y=y, t=t, reveal=reveal)
    os_ = [o for o, _ in ops]
    if y < -0.05:                      # a face laid over a plain wall: close its ends and top
        F.f(wall, [(x0, 0, zb), (x0, y, zb), (x0, y, H), (x0, 0, H)])
        F.f(wall, [(x1, y, zb), (x1, 0, zb), (x1, 0, H), (x1, y, H)])
        F.f(wall, [(x0, y, H), (x1, y, H), (x1, 0, H), (x0, 0, H)])
    for z, h, c, *more in bands:
        if more and more[0] > 0.03:
            F.box(c, x0, x1, z, z + h, more[0] - y, y, always=h > 0.25)
        else:
            band(F, c, x0, x1, z, h, os_, y=y)
    for o, r in ops:
        if K.FAR:
            continue
        kind = r.get("kind", "win")
        if kind == "blind":
            F.pane(wall, o, y + t)
        elif kind == "door":
            F.door(o, r["dcol"], y + t, glazed=r.get("glazed", 0.0), light=r.get("light", 0.0), leaves=r.get("leaves", 1))
            F.box("#b7b2a4", o.x0 - 0.12, o.x1 + 0.12, -0.5, o.z0, 0.3 - y, y, "FLRT")
            if o.z0 > 0.3:
                F.box("#b7b2a4", o.x0 - 0.12, o.x1 + 0.12, -0.5, o.z0 * 0.5, 0.6 - y, y - 0.3, "FLRT")
        elif kind == "shut":
            c = r["dcol"]
            F.rect(c, o.x0, o.x1, o.z0, o.z1, y + 0.08)
            z = o.z0 + 0.12
            while z < o.z1:
                F.rect("#5c5f62", o.x0, o.x1, z, z + 0.018, y + 0.075)
                z += 0.24
        else:
            c = r.get("col", col)
            F.sash(o, c, r.get("nx", 1), r.get("nz", 1), r.get("sill", sill), y=y, t=t, lit=r.get("lit"))
            for a in r.get("mull", ()):              # thick uprights of a three-light window
                x = o.x0 + o.w * a
                F.box(c, x - 0.06, x + 0.06, o.z0, o.top, 0.09 - y - t, y + t, "FLR")
        if r.get("head"):
            head(F, o, r["head"], r.get("hcol", "#e6e2d6"), -y)
        if r.get("stripe"):
            vous(F, o, r.get("sw", 0.32), r["stripe"])
        if r.get("vkey"):
            F.box(r["vkey"], o.cx - 0.11, o.cx + 0.11, o.top - 0.03, o.top + 0.36, 0.06)
        if r.get("guard"):
            F.railing(o.x0 - 0.1, o.x1 + 0.1, o.z0 + 0.02, 0.35, 0.2)
        if r.get("shutters"):
            for a in (o.x0 - 0.5, o.x1 + 0.04):
                F.box(r["shutters"], a, a + 0.46, o.z0, o.z1, 0.06)
    return os_


def shop(F, top, col, fascia, parts, text="", ink="#e8d9a8", x0=0.0, x1=None, wall=None, **k):
    """a shopfront on this front, a little in from the party walls"""
    x1 = F.W if x1 is None else x1
    g = 0.06
    if wall:
        F.rect(wall, x0, x0 + g, -0.6, top, 0)
        F.rect(wall, x1 - g, x1, -0.6, top, 0)
    k.setdefault("size", 0.3)
    F.shopfront(x0 + g, x1 - g, top, col, fascia, parts, text=text, ink=ink, **k)


def bay(F, cx, w, out, storeys, col, z0, z1, k=0.55, roof="#7d7f82", sill=None, glass="#ecebe4", nx=0, head=None, stripes=None, foot=True):
    """a canted bay: storeys = [(window sill height, window height)]; col is the bay's own wall"""
    x0, x1 = cx - w / 2, cx + w / 2
    pts = [(x0, 0.0), (x0 + k, -out), (x1 - k, -out), (x1, 0.0)]
    gp = lambda p: (F.game(p[0], p[1], 0)[0], F.game(p[0], p[1], 0)[2])
    ins = gp((cx, 2.0))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        f = Frame(gp(a), gp(b), ins, F.y0)
        ops = []
        for z, h in storeys:
            ops.append(Op(f.W / 2, f.W - (0.24 if i != 1 else 0.3), z, h))
        f.wall(col, 0, f.W, z0, z1, ops, t=0.08)
        for o in ops:
            f.sash(o, glass, (nx + 1 if o.w > 1.3 else nx), 1, sill, t=0.08)
            if o.w > 1.3 and not K.FAR:
                f.box(glass, o.cx - 0.05, o.cx + 0.05, o.z0, o.z1, 0.02, 0.08, "FLR")
        for z, h, c in stripes or ():
            band(f, c, 0, f.W, z, h, ops)
    q = [(x0 - 0.1, 0.0), (x0 + k - 0.06, -out - 0.1), (x1 - k + 0.06, -out - 0.1), (x1 + 0.1, 0.0)]
    F.f(roof, [(x, y, z1 + 0.14) for x, y in q])
    F.f(col, [(x, y, z0) for x, y in q[::-1]])
    for a, b in zip(q, q[1:]):
        F.f(head or col, [(a[0], a[1], z1 - 0.06), (b[0], b[1], z1 - 0.06), (b[0], b[1], z1 + 0.14), (a[0], a[1], z1 + 0.14)])
    if foot and z0 > 2 and not K.FAR:
        F.f(col, [(x0 + k, -out, z0), (x0, 0, z0), (cx, 0, z0 - 0.7)])
        F.f(col, [(x1 - k, -out, z0), (x0 + k, -out, z0), (cx, 0, z0 - 0.7)])
        F.f(col, [(x1, 0, z0), (x1 - k, -out, z0), (cx, 0, z0 - 0.7)])


def gable(F, x0, x1, z, rise, kind, mat, cope="#cfc8b6", thick=0.32, wins=(), glass="#ecebe4", ball=True, stripes=None, head_=None):
    """a gable or shaped parapet above height z"""
    w, m = x1 - x0, (x0 + x1) / 2
    P = {
        "tri": [(0, 0), (1, 0), (0.5, 1)],
        "pt": [(0, 0), (1, 0), (1, .14), (.88, .14), (.5, 1), (.12, .14), (0, .14)],
        "step": [(0, 0), (1, 0), (1, .28), (.84, .28), (.84, .54), (.68, .54), (.68, .8), (.6, .8), (.6, 1), (.4, 1), (.4, .8), (.32, .8), (.32, .54), (.16, .54), (.16, .28), (0, .28)],
        "ped": [(0, 0), (1, 0), (1, .45), (.86, .45), (.86, .55), (.5, 1), (.14, .55), (.14, .45), (0, .45)],
        "dutch": [(0, 0), (1, 0), (1, .2), (.93, .24), (.86, .36), (.82, .55), (.72, .62), (.68, .8), (.6, .93), (.5, 1), (.4, .93), (.32, .8), (.28, .62), (.18, .55), (.14, .36), (.07, .24), (0, .2)],
        "curve": [(0, 0), (1, 0), (1, .18), (.92, .2)] + [(.5 + .42 * math.cos(math.pi * t / 10), .34 + .66 * math.sin(math.pi * t / 10)) for t in range(11)] + [(.08, .2), (0, .18)],
        "seg": [(0, 0), (1, 0), (1, .35)] + [(.5 + .38 * math.cos(math.pi * t / 8), .4 + .6 * math.sin(math.pi * t / 8)) for t in range(9)] + [(0, .35)],
    }[kind]
    p = [(x0 + w * a, z + rise * b) for a, b in P]
    F.f(mat, [(x, 0, h) for x, h in p])
    F.f(mat, [(x, thick, h) for x, h in p[::-1]])
    for a, b in list(zip(p, p[1:] + p[:1]))[1:]:
        if K.FAR or abs(a[0] - b[0]) < 0.03 * w:
            F.f(mat, [(b[0], 0, b[1]), (a[0], 0, a[1]), (a[0], thick, a[1]), (b[0], thick, b[1])])
            continue
        o, c = 0.07, 0.11
        if abs(a[1] - b[1]) < 0.01:          # the flat top of a step: a whole slab, with its ends and underside
            F.box(cope, min(a[0], b[0]) - 0.03, max(a[0], b[0]) + 0.03, a[1] - 0.02, a[1] + c, o, thick + o, "FKLRTB")
            continue
        F.f(cope, [(b[0], -o, b[1] + c), (a[0], -o, a[1] + c), (a[0], thick + o, a[1] + c), (b[0], thick + o, b[1] + c)])
        F.f(cope, [(b[0], -o, b[1] - 0.02), (a[0], -o, a[1] - 0.02), (a[0], -o, a[1] + c), (b[0], -o, b[1] + c)])
        F.f(cope, [(b[0], thick + o, b[1] - 0.02), (a[0], thick + o, a[1] - 0.02), (a[0], thick + o, a[1] + c), (b[0], thick + o, b[1] + c)][::-1])
    for sz, sh, c in stripes or ():
        # a course across the gable, as wide as it is there
        zz, xs = z + rise * sz, []
        for a, b in zip(p, p[1:] + p[:1]):
            if (a[1] - zz) * (b[1] - zz) < 0:
                xs.append(a[0] + (b[0] - a[0]) * (zz - a[1]) / (b[1] - a[1]))
        if len(xs) >= 2:
            band(F, c, min(xs) + 0.08, max(xs) - 0.08, zz, sh, [Op(m + fx * w, ww, z + wz, wh) for fx, wz, ww, wh in wins])
    for fx, wz, ww, wh in wins:
        pwin(F, m + fx * w, z + wz, ww, wh, glass, head=head_)
    if ball:
        F.cyl(cope, m, thick / 2, z + rise, z + rise + 0.3, 0.09, 0.06, 6)
        F.blob(cope, m, thick / 2, z + rise + 0.42, 0.17)


def pwin(F, x, z, w, h, col="#ecebe4", nx=1, nz=1, head=None, out=0.03, y=0.0):
    """a window set on a wall face (gables, dormers)"""
    if K.FAR:
        F.rect(("rc_glass", "#000000"), x - w / 2, x + w / 2, z, z + h, y - 0.03)
        return
    o = Op(x, w, z, h)
    F.rect(("rc_glass", K.rng.choice(["#000000", "#ffb060", "#000000"])), o.x0, o.x1, o.z0, o.z1, y - 0.012)
    F.frame(o, col, y - 0.012, 0.07, 0.04)
    F.bars(o, col, y - 0.012, nx, nz)
    F.box("#dedbd0", o.x0 - 0.08, o.x1 + 0.08, z - 0.09, z, 0.09 - y, y)
    if head:
        F.box(head, o.x0 - 0.08, o.x1 + 0.08, o.z1, o.z1 + 0.18, 0.05 - y, y)


def gdormer(F, x, y, z, w, h, col, roof, rise=0.55, depth=1.7, frame=None):
    """a dormer with a small gable of its own, its face at depth y"""
    F.box(col, x - w / 2, x + w / 2, z - 0.4, z + h, -y, y + depth, "FLR", always=True)
    pwin(F, x, z + 0.1, w - 0.3, h - 0.18, frame or col, y=y)
    a, b, m, zt = x - w / 2 - 0.14, x + w / 2 + 0.14, x, z + h
    y0, y1 = y - 0.16, y + depth + 0.7
    F.f(col, [(x - w / 2, y, zt), (x + w / 2, y, zt), (m, y, zt + rise * 0.92)])
    F.f(roof, [(a, y1, zt - 0.06), (a, y0, zt - 0.06), (m, y0, zt + rise), (m, y1, zt + rise)])
    F.f(roof, [(b, y0, zt - 0.06), (b, y1, zt - 0.06), (m, y1, zt + rise), (m, y0, zt + rise)])
    if not K.FAR:
        for p, q in (((a, y0, zt - 0.1), (m, y0, zt + rise - 0.03)), ((b, y0, zt - 0.1), (m, y0, zt + rise - 0.03))):
            F.beam(col if not isinstance(col, tuple) else "#ecebe4", p, q, 0.1, 0.05)


def coping(F, x0, x1, H, mat="#bdb7a8", h=0.12, out=0.08):
    F.box(mat, x0, x1, H, H + h, out, 0.3, "FKLRT", always=True)


def corn(F, x0, x1, H, mat, out=0.28, brackets=False):
    """a moulded cornice whose top is the wall's top"""
    F.box(mat, x0, x1, H - 0.42, H - 0.22, out * 0.4, always=True)
    F.box(mat, x0, x1, H - 0.22, H + 0.06, out, 0.25, "FKLRTB", always=True)
    if brackets and not K.FAR:
        F.dentils(mat, x0, x1, H - 0.4, out * 0.9, 0.18, 0.12, 0.55)


def rail_run(pts, h=1.1, base=0.0, col="#1b1c1e", gap=0.14, wall=None, wh=0.4, ww=0.25, posts=2.4, y=None, spikes=True, solid=True):
    """railings (or, with gap = 0, only a wall) along game points, following the ground"""
    for a, b in zip(pts, pts[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(round(L / 4.0)))
        for i in range(n):
            p = tuple(a[k] + (b[k] - a[k]) * i / n for k in range(2))
            q = tuple(a[k] + (b[k] - a[k]) * (i + 1) / n for k in range(2))
            y0 = y if y is not None else min(ground(*p), ground(*q))
            F = Frame(p, q, (p[0] + (q[1] - p[1]), p[1] - (q[0] - p[0])), y0)
            z = 0.0
            if wall:
                F.box(wall, 0, F.W, -0.6, wh, ww / 2, ww / 2, "FKLR", always=True)
                F.box("#bcb5a5", 0, F.W, wh, wh + 0.07, ww / 2 + 0.04, ww / 2 + 0.04, "FKLRT", always=True)
                z = wh + 0.07
            if gap:
                for zz in (z + 0.1, z + h - 0.14):
                    F.box(col, 0, F.W, zz, zz + 0.04, 0.02, 0.02, "FKTB")
                m = max(2, int(F.W / gap))
                for j in range(m + 1):
                    x = F.W * j / m
                    if not K.FAR:
                        F.box(col, x - 0.011, x + 0.011, z, z + h, 0.011, 0.011, "FKLR")
                        if spikes:
                            F.cyl(col, x, 0, z + h, z + h + 0.1, 0.022, 0.0, 4)
                if K.FAR:
                    F.box(col, 0, F.W, z + h - 0.12, z + h - 0.06, 0.02, 0.02, "FKT", always=True)
            if solid and not K.FAR:
                SOLID.append(["wall", p, q, y0 - 0.5, y0 + z + (h if gap else 0.0)])


def bush(F, x, y, z, r, col="#4d6b38", tall=1.0):
    """leafy lump: an uneven ball in the foliage texture"""
    n, m = (8, 5) if not K.FAR else (5, 3)
    c = [int(col[i:i + 2], 16) for i in (1, 3, 5)]
    P = []
    for j in range(m + 1):
        a = math.pi * j / m
        P.append([(x + r * K.rng.uniform(.8, 1.15) * math.sin(a) * math.cos(2 * math.pi * i / n), y + r * K.rng.uniform(.8, 1.15) * math.sin(a) * math.sin(2 * math.pi * i / n), z - r * tall * math.cos(a) * K.rng.uniform(.9, 1.1)) for i in range(n)])
    for j in range(m):
        for i in range(n):
            k = (i + 1) % n
            s = K.rng.uniform(.75, 1.25)
            q = ("s2_leaf", "#%02x%02x%02x" % tuple(min(255, int(v * s)) for v in c))
            a, b, d, e = P[j][i], P[j][k], P[j + 1][k], P[j + 1][i]
            if j:
                F.f(q, [a, b, d])
            if j < m - 1:
                F.f(q, [a, d, e])


def pier(x, z, h, w=0.45, mat=("s2_rend", "#e4e0d4"), ball=False, y=None, cap="#d9d4c6"):
    y0 = ground(x, z) if y is None else y
    F = Frame((x - w / 2, z), (x + w / 2, z), (x, z - 1), y0)
    F.box(mat, 0, w, -0.5, h, w / 2, w / 2, "FKLR", always=True)
    F.box(cap, -0.06, w + 0.06, h, h + 0.12, w / 2 + 0.06, w / 2 + 0.06, "FKLRTB", always=True)
    if ball:
        F.cyl(cap, w / 2, 0, h + 0.12, h + 0.24, 0.1, 0.07, 6)
        F.cyl(cap, w / 2, 0, h + 0.24, h + 0.36, 0.12, 0.21, 8, cap=False)
        F.cyl(cap, w / 2, 0, h + 0.36, h + 0.52, 0.21, 0.19, 8, cap=False)
        F.cyl(cap, w / 2, 0, h + 0.52, h + 0.66, 0.19, 0.03, 8)
    if not K.FAR:
        SOLID.append(["wall", (x - w / 2, z), (x + w / 2, z), y0 - 0.5, y0 + h])


# ================================================================== surfaces: (texture, colour)
def soft(c, k):
    r = [int(c[i:i + 2], 16) for i in (1, 3, 5)]
    m = sum(r) / 3.0
    return "#%02x%02x%02x" % tuple(int(v + (m - v) * k) for v in r)


SHADE = [1.0, 1.0, 1.0]      # paint, red brick, stock: the north fronts stand in the sun, the south ones in shade


def scale(c, k, w=(1.0, 1.0, 1.0)):
    return "#%02x%02x%02x" % tuple(min(255, int(int(c[i:i + 2], 16) * k * w[j])) for j, i in enumerate((1, 3, 5)))


def BR(c): return ("s2_brick", scale(soft(c, 0.12), SHADE[1]))
def ST(c): return ("s2_stock", scale(soft(c, 0.2), SHADE[2], (1.02, 0.95, 1.0)))
def PT(c): return ("s2_ptd", scale(c, SHADE[0]))            # painted brick
def RN(c): return ("s2_rend", scale(c, SHADE[0]))           # render, stucco, stone
def TL(c): return ("s2_tile", c)
def SL(c): return ("s2_slate", c)


WHITE, STONE, IRON, GOLD, CREAM = "#ecebe4", "#d9d2bf", "#1b1c1e", "#b8944e", "#e6dcc0"
W3 = [("d", 1.0), ("w", 2.6)]


def plain(i, H, wall, top, col, fascia, parts, text="", name="", n=2, z1=None, z2=None, w=1.05, h1=1.75, h2=1.4, head_=None, hcol=STONE,
          sill="#dedbd0", nx=1, nz=1, wcol=WHITE, cope=True, cornice=None, bands=(), rear=None, D=8.5, side=None, quoin=None, finish=None, reveal=None, arch="", xs=None, **k):
    """three storeys, a shop below two rows of windows: most of the street"""
    b = B(i, H, side or wall, rear=rear, D=D)
    z1 = z1 or top + 0.85
    z2 = z2 or z1 + h1 + (H - z1 - h1 - h2) * 0.6
    for F in b.fr[:1]:
        facade(F, wall, H, [R(z1, h1, n, w, xs=xs, nx=nx, nz=nz, head=head_, hcol=hcol, arch=arch), R(z2, h2, n, w, xs=xs, nx=nx, nz=nz, head="lin" if head_ in ("hood", "ped", "cped") else head_, hcol=hcol, arch=arch)],
               zb=top - 0.3, sill=sill, col=wcol, bands=bands, reveal=reveal)
        shop(F, top, col, fascia, parts, text=text, wall=wall, **k)
        if quoin:
            F.quoins(quoin, 0.0, top + 0.1, H - 0.5, 1)
            F.quoins(quoin, F.W, top + 0.1, H - 0.5, -1)
        if cornice:
            corn(F, 0, F.W, H, cornice, brackets=True)
        elif cope:
            coping(F, 0, F.W, H)
        if finish:
            finish(F, b)
    for F in b.fr[1:]:
        F.rect(wall, 0, F.W, -0.6, H)
    b.done(name or text)
    return b


# ================================================================== north side, west to east

def house_a(F, x0, x1, wall, left, dcol, H=6.0, shopf=False, dorm="#ecebe4", roof=TL("#5a463a"), basement=True):
    """terrace type A: two storeys and an attic; `left`: the door is on the left"""
    W = x1 - x0
    d, t = (0.21, 0.66) if left else (0.79, 0.34)
    up = R(3.75, 1.35, xs=[d, t], w=0.82, arch="seg", rise=0.16, head="ear", hcol="#efeee8", nx=0)
    if shopf:
        facade(F, wall, H, [R(3.75, 1.35, xs=[0.27, 0.73], w=0.82, arch="seg", rise=0.16, head="ear", hcol="#efeee8", nx=0)], x0, x1, zb=2.7)
        shop(F, 2.95, "#4a3a30", "#e9e4d8", [("w", 1.6), ("d", 0.9)], x0=x0, x1=x1, fh=0.3, lights=0)
        F.rect("#cfc8b8", x0 + .35, x0 + W * .6, .8, 2.35, -.08)      # blinds down behind the glass
        n = 14
        for j in range(n):             # the scalloped awning
            a, c = x0 + 0.1 + (W - 0.2) * j / n, x0 + 0.1 + (W - 0.2) * (j + 1) / n
            m = "#dfc3bb" if j % 2 else "#f2eee6"
            if K.FAR:
                continue
            F.f(m, [(a, -1.0, 2.62), (c, -1.0, 2.62), (c, 0, 3.2), (a, 0, 3.2)])
            F.f(m, [(a, -1.0, 2.62), ((a + c) / 2, -1.0, 2.4), (c, -1.0, 2.62)])
            F.f("#8d857c", [(c, -0.99, 2.62), (a, -0.99, 2.62), (a, 0, 3.18), (c, 0, 3.18)])
    else:
        facade(F, wall, H, [up,
                            R(0.95, 1.55, xs=[t], w=1.5, arch="seg", rise=0.18, head="ear", hcol="#efeee8", nx=0, mull=(0.22, 0.78)),
                            R(0.32, 2.05, xs=[d], w=0.85, arch="seg", rise=0.14, head="ear", hcol="#efeee8", kind="door", dcol=dcol)], x0, x1)
        F.box("#eceae2", x0 + (0 if not left else W * 0.42), x1 - (0 if left else W * 0.42), -0.6, 0.5, 0.04, faces="FT")
        if basement:
            F.rect(("rc_glass", "#000000"), x0 + W * t - 0.5, x0 + W * t + 0.5, 0.08, 0.36, -0.05)
    F.dentils(wall, x0, x1, H - 0.14, 0.1, 0.14, 0.12, 0.3)
    gdormer(F, x0 + W * 0.5, 1.0, H + 0.95, 1.35, 1.35, dorm, roof)


def party(F, x, H, D, rise, mat, up=0.32):
    """the raised wall between two roofs"""
    if K.FAR:
        return
    a, m, z = 0.0, D / 2, H
    for s, pts in ((-1, [(0, z - 0.05), (0, z + up), (m, z + rise + up), (D, z + up), (D, z - 0.05)]), (1, None)):
        p = [(0, z - 0.05), (D, z - 0.05), (D, z + up), (m, z + rise + up), (0, z + up)]
        q = [(x + s * 0.14, y, h) for y, h in p]
        F.f(mat, q if s > 0 else q[::-1])
    for (y0, h0), (y1, h1) in (((0, z + up), (m, z + rise + up)), ((m, z + rise + up), (D, z + up))):
        F.f("#9c948a", [(x - 0.17, y0, h0), (x + 0.17, y0, h0), (x + 0.17, y1, h1), (x - 0.17, y1, h1)])
    F.f(mat, [(x - 0.14, 0, z - 0.05), (x + 0.14, 0, z - 0.05), (x + 0.14, 0, z + up), (x - 0.14, 0, z + up)])


def gable_end(i, left, name):
    stock = ST("#b39a62")
    H, D = 7.7, 7.5
    b = B(i, H, stock, D=D, roof=("y", 3.0, TL("#5a463a"), 0.35), rear=6.0)
    F = b.F
    W = F.W
    d = 0.2 if left else 0.8
    facade(F, stock, H, [R(1.05, 1.75, xs=[0.62 if left else 0.4], w=1.55, arch="seg", rise=0.2, head="ear", hcol="#f0efe9", mull=(0.22, 0.78), nz=3, nx=0),
                         R(4.05, 1.6, xs=[0.62 if left else 0.4], w=1.55, arch="seg", rise=0.2, head="ear", hcol="#f0efe9", mull=(0.22, 0.78), nz=3, nx=0),
                         R(0.62, 2.1, xs=[d], w=0.85, arch="seg", rise=0.14, head="ear", hcol="#f0efe9", kind="door", dcol="#1d1f22")])
    pwin(F, W * 0.5, H + 0.0, 0.95, 1.45, nx=0)
    F.arch_band("#f0efe9", Op(W * 0.5, 0.95, H, 1.45, "seg", 0.15), 0.2, 0.05, foot=False)
    F.box("#eceae2", 0, W, -0.6, 0.62, 0.05, faces="FT")
    pwin(F, W * (0.62 if left else 0.4), 0.05, 1.2, 0.42, nx=0, nz=0, out=0.06, y=-0.05)
    for s in (0, 1):                     # white bargeboards
        a, c = (-0.4, W / 2) if s == 0 else (W + 0.4, W / 2)
        F.beam("#e7e2d4", (a, -0.36, H - 0.42), (c, -0.36, H + 2.98), 0.08, 0.06)
    b.done(name)


def terrace_a():
    if not K.FAR:
        SKIPPED.append(BLD[53][0][0])            # mapped beside the gable house, gone in the pictures: open ground
    gable_end(8, True, "gable-end house, west")
    H, D, rise, tile = 6.0, 6.6, 4.1, TL("#5a463a")
    dirty, white, brown = ST("#9d8a5c"), PT("#dccbb4"), ST("#8b744c")
    for i, wall, left, dcol, sh, dorm, nm in ((7, dirty, False, "#2b6ca3", False, "#efeee8", "terrace house"), (3, white, True, "#ddd6c6", False, "#efeee8", "terrace house"),
                                              (6, brown, True, "", True, "#dfe3da", "terrace house, old shop"), (5, brown, True, "#e2ddd0", False, "#efeee8", "terrace house")):
        b = B(i, H, wall, D=D, rear=5.2, roof=("x", rise, tile))
        house_a(b.F, 0, b.F.W, wall, left, dcol, H, sh, dorm)
        party(b.F, 0.0, H, D, rise, brown)
        b.F.chimney(brown, b.F.W - 0.35, D / 2, H + rise - 1.0, H + rise + 1.1, 0.75, 1.3, 4)
        b.done(nm)
    b = B(4, H, brown, D=D, rear=5.2, roof=("x", rise, tile), cuts=(0.4,))
    house_a(b.fr[0], 0, b.fr[0].W, brown, False, "#1d1f22", H, dorm="#2a3230")
    F, wt = b.fr[1], PT("#e9e6dc")
    w = F.W
    facade(F, wt, H, [R(3.75, 1.35, xs=[0.1, 0.36, 0.72, 0.93], w=0.8, arch="seg", rise=0.16, head="ear", hcol="#f2f1ec", nx=0),
                      R(0.32, 2.05, xs=[0.12], w=0.85, kind="door", dcol="#6d2f35"),
                      R(0.75, 1.75, xs=[0.42, 0.8], w=1.3, col="#3a3029", nx=1, nz=1)])
    F.box("#dfe6ea", 0.95, w, 2.92, 3.12, 0.32)
    F.box("#3d2a24", w * .54 - .75, w * .54 + .75, 3.95, 5.1, .06)
    F.text("RIVERSIDE", w * 0.54, 4.75, 0.08, 0.2, "#e6dccb", 1.3)
    F.text("KITCHEN", w * 0.54, 4.35, 0.08, 0.2, "#e6dccb", 1.3)
    for x in (0.27, 0.77):
        gdormer(F, w * x, 1.0, H + 0.95, 1.35, 1.35, "#efeee8", tile)
    party(b.fr[0], 0, H, D, rise, brown)
    party(F, 0, H, D, rise, brown)
    F.chimney(brown, 0.0, D / 2, H + rise - 1.0, H + rise + 1.2, 0.9, 1.5, 5)
    b.done("terrace house and white restaurant")
    gable_end(2, False, "gable-end house, east")


def pink_row():
    pk = PT("#e9d3cb")
    spec = ((35, "#2a55b0", "#efe6c8", [("w", 2.4), ("d", 0.9)], "FOOT CARE", "#2a3a80", [0.6], [0.6]),
            (34, "#b8474a", "#d9a29a", [("w", 1.8), ("d", 0.8), ("w", 1.0)], "BEAUTY ROOM", "#7a2030", [0.85], []),
            (33, "#1f4a55", "#24525c", [("d", 0.9), ("w", 2.4)], "OLD STREET STUDIO", "#d8c890", [0.55], []),
            (32, "#9f98a0", "#dfe8dc", [("w", 1.5), ("d", 0.9), ("w", 1.5)], "HAIR LOUNGE", "#4a5a50", [0.52], [0.52]))
    H = 9.7
    for i, col, fas, parts, text, ink, r1, r2 in spec:
        b = B(i, H, pk, D=8.5, rear=6.5)
        F = b.F
        blind = [0.25] if i != 32 else []
        rows = [R(4.35, 1.7, xs=r1, w=1.0, nx=2, nz=3), R(7.35, 1.35, xs=r2 or r1, w=1.0, nx=2, nz=3, **({} if r2 else {"kind": "blind"}))]
        if blind:
            rows += [R(4.35, 1.7, xs=blind, w=1.0, kind="blind"), R(7.35, 1.35, xs=blind, w=1.0, kind="blind")]
        facade(F, pk, H, rows, zb=3.2)
        shop(F, 3.5, col, fas, parts, text, ink, trim=col, mull=3, wall=pk, riser=0.75)
        coping(F, 0, F.W, H, "#d8c4bb", 0.1, 0.05)
        if i in (34, 33):
            F.hanging(F.W * 0.95, 5.2, 0.35, 0.6, 0.6, "#2a2a2c")
        if i == 35:
            f = Frame((-1072.7, 712), (-1071.1, 718.6), (-1068, 716), b.y0) if False else None
        b.done("pink row")


def deco():
    pale, gr = RN("#d3e2d4"), "#9db3a4"
    H = 7.4
    b = B(16, H, BR("#8a5a42"), D=12, rear=5.5)
    F = b.F
    W = F.W
    xs = [0.14, 0.3, 0.5, 0.7, 0.86]
    facade(F, pale, H, [R(4.25, 1.85, xs=xs[:2] + xs[3:], w=0.85, nx=1, nz=0, col="#7e8a86"), R(4.25, 2.3, xs=[0.5], w=1.1, nx=1, nz=0, col="#7e8a86")], zb=3.2, sill=gr)
    # the middle rises in steps; a zigzag runs under every top
    for a, c, z in ((0.0, 1.0, H), (0.33, 0.67, H + 0.75), (0.4, 0.6, H + 1.5)):
        F.box(pale, W * a, W * c, (H if z == H else z - 0.75) - 0.02, z + 0.02, 0.02 if z > H else 0.0, 0.5, "FKLRT", always=True)
        n = max(3, int(W * (c - a) / 0.5))
        if not K.FAR:
            for j in range(n):
                x = W * a + 0.15 + (W * (c - a) - 0.3) * j / n
                s = (W * (c - a) - 0.3) / n
                F.beam(gr, (x, -0.04, z - 0.42), (x + s / 2, -0.04, z - 0.2), 0.06, 0.05)
                F.beam(gr, (x + s / 2, -0.04, z - 0.2), (x + s, -0.04, z - 0.42), 0.06, 0.05)
    for x, z in ((0.05, H + .35), (0.22, H + .5), (0.385, H + 1.35), (0.615, H + 1.35), (0.78, H + .5), (0.95, H + .35)):
        for d in (-0.13, 0.0, 0.13):
            F.box(gr if d else "#c5d3c7", W * x + d - 0.055, W * x + d + 0.055, 5.0 if 0.3 < x < 0.7 else 5.4, z, 0.16, 0.05, always=True)
    shop(F, 3.55, "#b9c8bd", "#e4ebe0", [("w", 1.0), ("d", 0.5), ("w", 2.4), ("w", 1.6)], "OLD HIGH STREET ARTS", "#5a665f", size=0.42, fh=0.75, lights=0, riser=0.45, trim="#a9bbb0", wall=pale)
    b.done("Art Deco shop")


def bow_shops():
    br = ST("#94784f")
    H = 9.3
    b = B(15, H, br, D=9.5, rear=8.0)
    F = b.F
    W = F.W
    facade(F, br, H, [R(4.4, 1.65, 4, 1.0, nx=2, nz=3, head="wedge", hcol="#a5834f"), R(7.2, 1.3, 4, 1.0, nx=2, nz=3, head="wedge", hcol="#a5834f")], zb=3.2, bands=[(8.85, 0.1, "#8b7048", 0.04)])
    c = "#4c5b69"
    shop(F, 3.55, c, "#3f4d5a", [("d", 0.9), ("w", 2.7), ("d", 0.9), ("w", 2.7)], "PIER HOUSE STUDIO", "#d8b45a", trim=c, mull=5, lights=0, wall=br, riser=0.85, goods=["#d8d2c4", "#b9b2a2", "#8f9a8a"])
    if not K.FAR:
        for x in (W * 0.33, W * 0.83):        # the bow windows
            pts = [(x + 1.35 * -math.cos(math.pi * t / 6), -0.12 - 0.42 * math.sin(math.pi * t / 6)) for t in range(7)]
            for p, q in zip(pts, pts[1:]):
                F.f(c, [(p[0], p[1], -0.4), (q[0], q[1], -0.4), (q[0], q[1], 0.85), (p[0], p[1], 0.85)])
                F.f(c, [(p[0], p[1], 2.7), (q[0], q[1], 2.7), (q[0], q[1], 2.95), (p[0], p[1], 2.95)])
                F.f("rc_clear", [(p[0], p[1], 0.85), (q[0], q[1], 0.85), (q[0], q[1], 2.7), (p[0], p[1], 2.7)])
                F.beam("#5b6b79", (p[0], p[1], 0.85), (p[0], p[1], 2.7), 0.045)
                for z in (0.87, 1.32, 1.78, 2.24, 2.68):
                    F.beam("#5b6b79", (p[0], p[1], z), (q[0], q[1], z), 0.035)
            F.f(c, [(p[0], p[1], 0.86) for p in pts])
            F.f(c, [(p[0], p[1], 2.95) for p in pts])
        F.hanging(W * 0.6, 6.3, 0.35, 0.6, 0.5, "#33383c")
    coping(F, 0, W, H, "#7f6a48")
    b.done("bow-windowed shop")


def ship_inn():
    aq = PT("#b5d3d2")
    b = B(14, 6.6, aq, D=9, rear=5.6, cuts=(0.42,), clear=5.2)
    f, F = b.fr
    aq2 = RN("#a9cbd0")
    W = f.W
    facade(f, aq2, 6.6, [R(4.0, 1.6, xs=[0.27, 0.75], w=1.0, nx=1, nz=3, sill="#c9a15a")], zb=3.1)
    coping(f, 0, W, 6.6, "#7f9da3", 0.14, 0.1)
    f.text("THE SHIP INN", W * 0.5, 6.05, 0.03, 0.46, "#3d4a5c", W * 0.75)
    H = 9.0
    G_ = F.W
    F.f(aq, [(0, 0, 6.6), (0, 9, 6.6), (0, 9, H), (0, 0, H)][::-1])
    F.f(aq, [(G_, 0, 6.6), (G_, 9, 6.6), (G_, 9, H), (G_, 0, H)])
    F.f(aq, [(G_, 9, 6.6), (0, 9, 6.6), (0, 9, H), (G_, 9, H)])
    F.f("s2_flat", [(0, 0, H), (G_, 0, H), (G_, 9, H), (0, 9, H)])
    facade(F, aq, H, [R(4.0, 1.5, 4, 0.95, nx=1, nz=3, sill="#c9a15a"), R(7.0, 1.1, 4, 0.95, nx=1, nz=2, sill="#c9a15a")], zb=3.1)
    coping(F, 0, G_, H, "#9ab9b8", 0.12, 0.06)
    k = "#17181a"
    for g, parts, tx in ((f, [("w", 1.2), ("w", 1.2), ("d", 1.1), ("w", 1.2)], "THE SHIP INN"), (F, [("p", 1.5), ("w", 1.4), ("p", 0.7), ("d", 0.9), ("w", 1.0)], "")):
        w = g.W
        ops, x, tot = [], 0.3, sum(p[1] for p in parts)
        rows = []
        for kd, q in parts:
            cw = q / tot * (w - 0.6)
            cx = (x + cw / 2) / w
            if kd == "w":
                rows.append(R(1.1, 1.5, xs=[cx], w=cw - 0.3, nx=1, nz=0, col=k, sill="#c9a15a", lit=True))
            elif kd == "d":
                rows.append(R(0.12, 2.5, xs=[cx], w=cw - 0.3, kind="door", dcol=k, leaves=2 if q > 1 else 1, glazed=0.35))
            x += cw
            g.box(k, x - 0.1, x + 0.1, -0.5, 2.75, 0.08, faces="FLR")
        facade(g, aq2, 3.1, rows)
        g.box(k, 0.0, 0.3, -0.5, 2.75, 0.08, faces="FLR")
        g.box(k, 0, w, -0.5, 0.35, 0.05, faces="FT")
        g.box(k, 0, w, 2.72, 3.25, 0.14, always=True)
        g.box(k, -0.05, w + 0.05, 3.25, 3.4, 0.28, always=True)
        if tx:
            g.text(tx, w * 0.62, 2.98, 0.16, 0.34, "#d8b45a", w * 0.5)
    if not K.FAR:                             # a sailing ship on the panel (own drawing)
        x0, z0, ink = 0.95, 1.0, "#3a4650"
        poly(F, "#cfe0df", [(x0 - 0.65, 0.85), (x0 + 0.65, 0.85), (x0 + 0.65, 2.6), (x0 - 0.65, 2.6)], 0.03, 0.03)
        poly(F, ink, [(x0 - 0.4, z0 + 0.12), (x0 + 0.38, z0 + 0.12), (x0 + 0.52, z0 + 0.34), (x0 - 0.5, z0 + 0.34)], 0.045, 0.01)
        for dx, h in ((-0.25, 1.0), (0.05, 1.25), (0.3, 0.95)):
            F.beam(ink, (x0 + dx, -0.05, z0 + 0.3), (x0 + dx, -0.05, z0 + 0.3 + h), 0.02)
            for s in (0.12, 0.45, 0.75):
                if s < h - 0.2:
                    poly(F, "#566470", [(x0 + dx - 0.14, z0 + .3 + s), (x0 + dx + 0.14, z0 + .3 + s), (x0 + dx + 0.11, z0 + .54 + s), (x0 + dx - 0.11, z0 + .54 + s)], 0.05, 0.01)
    f.lantern(0.1, 3.95, 0.7, 1.0)
    f.lantern(W * 0.5, 4.9, 0.7, 0.9)
    F.lantern(G_ * 0.62, 4.0, 0.6, 0.9)
    b.done("The Ship Inn")
    if not K.FAR:
        SOLID.append(["ring", [(q[0], q[1]) for q in b.fp], b.y0 + 6, b.y0 + 9.0])


def chatham_house():
    cr, oc = RN("#f0e3b4"), RN("#dfb876")
    H = 11.3
    b = B(42, H, cr, D=14, rear=6.5, clear=8.2, fe=[(-1000.9, 738), (-1011.3, 735.6)])
    F = b.F
    W = F.W
    rows = [R(0.95, 1.9, xs=[0.62, 0.86], w=1.05, nx=2, nz=3, col="#b98d45", sill=None), R(4.6, 2.2, 4, 1.05, nx=2, nz=3, col="#b98d45", sill="#e9dcb0"),
            R(8.3, 1.35, 4, 1.0, nx=2, nz=2, col="#b98d45", sill="#e9dcb0"), R(0.7, 2.2, xs=[0.36], w=1.0, kind="door", dcol="#7d2630", light=0.45)]
    facade(F, cr, H, [r for r in rows if r["z"] > 3], zb=3.7, bands=[(7.35, 0.14, "#f4ead0", 0.06)])
    facade(F, oc, 3.7, [r for r in rows if r["z"] < 3], bands=[(z, 0.03, "#b8904e") for z in (0.8, 1.3, 1.8, 2.3, 2.8, 3.3)])
    F.box("#ecd9a4", -0.05, W + 0.05, 3.62, 3.84, 0.14, always=True)
    corn(F, 0, W, H, "#f1e6c4", 0.22)
    # the porch: columns, lead roof and name
    px = W * 0.36
    F.box("#ddd3b8", px - 1.3, px + 1.3, -0.5, 0.68, 1.5, always=True)
    for s in range(3):
        F.box("#cfc6ad", px - 1.0, px + 1.0, -0.5, 0.51 - s * 0.19, 1.8 + s * 0.3, -1.5)
    for x in (px - 1.0, px + 1.0):
        F.cyl("#f2eee2", x, -1.25, 0.68, 3.1, 0.16, 0.13, 10, always=True)
        F.box("#f2eee2", x - 0.22, x + 0.22, 3.05, 3.2, 1.47, -1.03)
        F.box("#f2eee2", x - 0.2, x + 0.2, 0.68, 0.82, 1.45, -1.05)
    F.box("#f2eee2", px - 1.35, px + 1.35, 3.2, 3.65, 1.55, always=True)
    F.box("#4a4d52", px - 1.5, px + 1.5, 3.65, 3.78, 1.7, always=True)
    F.text("CHATHAM HOUSE", px, 3.42, 1.57, 0.2, "#4a4236", 2.0)
    # ochre screen walls either side, and the garden's railings with ball-topped piers
    y = b.y0
    pts = [(-1014.2, 737.6), (-1010.2, 738.4)], [(-1008.6, 738.7), (-998.6, 740.2)]
    for x0, x1 in ((-1.3, 0.0), (W, W + 1.3)):
        F.box(oc, x0, x1, -0.6, 3.3, -0.4, 0.7, "FKLRT", always=True)
    for pr in pts:
        rail_run(list(pr), 1.35, wall="#efece2", wh=0.45, y=y)
    for x, z, bl in ((-1010.2, 738.4, True), (-1008.6, 738.7, True), (-1014.2, 737.6, False), (-998.6, 740.2, False)):
        pier(x, z, 2.0, 0.5, "#efece2", bl, y=y)
    if not K.FAR:
        g = Frame((-1010.0, 738.4), (-1008.8, 738.7), (-1009, 730), y)
        for j in range(8):
            g.box(IRON, g.W * j / 7 - 0.012, g.W * j / 7 + 0.012, 0.05, 1.35 + 0.35 * math.sin(math.pi * j / 7), 0.012, 0.012, "FKLR")
        for z in (0.15, 1.2):
            g.box(IRON, 0, g.W, z, z + 0.04, 0.02, 0.02, "FKTB")
        for j in range(46):                   # shrubs in the garden
            t = K.rng.random()
            if j < 16:
                bush(F, W * (t if t < 0.18 or t > 0.52 else 0.52 + t / 2.2), -2.2 - K.rng.random() * 1.4, 0.35 + K.rng.random() * 0.6, 0.3 + K.rng.random() * 0.3, K.rng.choice(["#4d6b38", "#5f7d42", "#3f5a30", "#7a8f4d"]))
    b.done("Chatham House")


def canopy_shop():
    br = BR("#8a5a42")
    H = 3.7
    b = B(64, H, br, rear=3.6)
    F = b.F
    W = F.W
    shop(F, 2.95, "#7c7f80", "#e0b52e", [("w", 2.2), ("d", 1.3), ("w", 2.2), ("w", 2.2), ("w", 2.2)], "BICYCLES & REPAIRS", "#b02a24", trim="#8d9092", dcol="#b5302a", size=0.4, fh=0.6, lights=0, riser=0.3, wall=br,
         goods=["#c23b32", "#2f6fb0", "#e0b52e", "#2b2d30", "#d9d9d6"])
    F.rect(br, 0, W, 2.8, H)
    F.box("#e6e4dc", -0.2, W + 0.2, 3.1, 3.42, 2.2, 0.0, "FLRTB", always=True)
    for j in range(8):
        x = W * (j + 0.5) / 8
        F.box("#8a8c8c", x - 0.05, x + 0.05, 2.98, 3.1, 2.1)
    b.done("canopy shop")


def aqua_office():
    aq = PT("#a9cabf")
    H = 7.7
    b = B(61, H, RN("#bccbc2"), D=9, rear=6.4)
    F = b.F
    W = F.W
    facade(F, aq, H, [R(4.45, 1.75, 5, 1.0, nx=2, nz=3)], zb=3.2)
    c = "#a9c9bf"
    shop(F, 3.55, c, "#e6e2d0", [("w", 2.6), ("w", 2.6), ("p", 0.01)], "RIVERSIDE OFFICES", "#4b5a52", x1=W * 0.8, trim=c, riser=0.85, lights=0, mull=2, wall=aq)
    facade(F, aq, 3.55, [R(0.2, 2.1, xs=[0.5], w=1.0, kind="door", dcol="#2f7f83", arch="round")], x0=W * 0.8)
    F.box("#24282a", 0, W, -0.6, 0.18, 0.06, faces="FT")
    corn(F, 0, W, H, "#c5ded6", 0.2)
    if not K.FAR:
        F.hanging(W * 0.96, 6.9, 0.35, 0.8, 1.1, "#7a5a4c")
        # black S-shaped tie irons on the blank west flank
        f = flank(b, "L", RN("#bccbc2"))
        for x in (0.3, 0.7):
            p = [(f.W * x + 0.22 * math.sin(a), 4.6 + a * 0.13) for a in [j * math.pi / 5 for j in range(-5, 6)]]
            for a_, c_ in zip(p, p[1:]):
                f.beam("#1d1f20", (a_[0], -0.17, a_[1]), (c_[0], -0.17, c_[1]), 0.07, 0.05)
    F.chimney("#9a5a42", W * 0.2, 4.5, H, H + 0.9, 1.4, 0.5, 5)
    b.done("aqua-green offices")


def central_wharf():
    sg = PT("#b3c0ad")
    H = 9.9
    b = B(82, H, sg, D=9, rear=8.5, clear=5.0)
    F = b.F
    W = F.W
    facade(F, sg, H, [R(4.5, 1.75, 4, 0.95, nx=2, nz=3), R(7.45, 1.4, 4, 0.95, nx=2, nz=2)], zb=3.4)
    o = Op(W * 0.37, 4.1, 0.06, 2.1, "seg", 0.55)
    F.wall(sg, 0, W, -0.6, 3.4, [o], t=0.35)
    if not K.FAR:
        F.f("#2a2c28", [(o.x0, 0.6, 0.06), (o.x1, 0.6, 0.06), (o.x1, 0.6, 2.7), (o.x0, 0.6, 2.7)])
        g = "#87958a"
        for j in range(17):
            x = o.x0 + 0.05 + (o.w - 0.1) * j / 16
            F.box(g, x - 0.075, x + 0.075, 0.1, 2.2, -0.2, 0.26, "FLR")
        for z in (0.2, 1.05, 2.05):
            F.box(g, o.x0, o.x1, z, z + 0.16, -0.17, 0.25, "FT")
        F.door(Op(W * 0.87, 0.9, 0.15, 2.2), "#4d6b52", -0.04)
    F.box("#7f957f", 0, W, 3.0, 3.42, 0.08, always=True)
    F.text("CENTRAL WHARF", W * 0.37, 3.2, 0.1, 0.26, "#f7f3e4", 3.2)
    for x in (W * 0.76, W * 0.985):
        F.box("#a9bda5", x - 0.13, x + 0.13, -0.5, 2.75, 0.2)
    F.box("#a9bda5", W * 0.73, W, 2.75, 3.1, 0.35)
    coping(F, 0, W, H, "#a5b7a1")
    if not K.FAR:                                       # white weatherboards on the flank to the alley
        flank(b, "L", ("s2_board", "#ecebe4"))
        F.hanging(0.5, 6.4, 0.35, 0.7, 1.1, "#6d5a4e")
    b.done("Central Wharf")


def wharf_row():
    H = 8.9
    b = B(80, H, PT("#c9c6bd"), D=9.5, rear=7.2, clear=5.2, cuts=(0.2, 0.405, 0.62, 0.815))
    cols = [PT("#c2d0be"), PT("#e9dca4"), PT("#cdcbe0"), PT("#e6ccc9"), RN("#eceae4")]
    spec = [("#8fa08c", "#dfe3d6", [("d", .8), ("w", 3.4)], "FLOWERS", "#4d5c4c", 3), ("#4a3d36", "#f0ece2", [("w", 4.4)], "BAKERY", "#c0653a", 3),
            ("#c5c9d8", "#d3d6e2", [("d", .8), ("w", 3.2)], "RECRUITMENT", "#8a90a8", 2), ("#6f6a78", "#8d7f8e", [("w", 3.2), ("d", .8)], "ACCOUNTS", "#efe8dc", 2),
            ("#5a4038", "#6b4a40", [("w", 4.4)], "WHARF CLINIC", "#d8b45a", 1)]
    for j, (F, wall, (c, fas, parts, tx, ink, mu)) in enumerate(zip(b.fr, cols, spec)):
        W = F.W
        arch = {} if j != 1 and j != 2 else {"arch": "seg", "rise": 0.12}
        facade(F, wall, H, [R(4.2, 1.75, 2, 1.05, nx=2, nz=3, **arch), R(7.05, 1.25, 2, 1.05, nx=2, nz=2, **arch)], zb=3.2)
        shop(F, 3.45, c, fas, parts, tx, ink, trim=c, mull=mu, riser=0.45, wall=wall, cornice="#4a4744")
        coping(F, 0, W, H, "#cfcabd", 0.1, 0.06)
        F.hanging(0.1, 5.9, 0.35, 0.85, 1.05, "#5f4a40")
        if j == 4:
            for k in range(14):
                F.box("#e2dfd6", W - 0.9, W, 3.6 + k * 0.38, 3.92 + k * 0.38, 0.04, faces="FL")
            F.box("#23325a", 0.2, W - 0.2, 0.0, 0.75, 0.09, faces="FT")
    b.done("five coloured wharf fronts")


def almshouses():
    red, tile = BR("#96583f"), TL("#7a4e3a")
    b = B(66, 5.5, red, D=3.5, rear=4.4)
    F = b.F
    W = F.W
    facade(F, red, 5.5, [R(0.9, 2.0, xs=[0.5], w=W * .36, arch="round", kind="blind"), R(4.25, 0.65, xs=[0.5], w=W * .4, kind="blind")], t=0.12)
    F.arch_band(BR("#b5694a"), Op(W / 2, W * .36, 0.9, 2.0, "round"), 0.24, 0.02, foot=False)
    F.box("#e8e6de", 0, W, -0.6, 0.85, 0.05, faces="FT")
    coping(F, 0, W, 5.5, "#8d6250", 0.14, 0.12)
    for x in (-2.5, -1.3, -.1):                  # the mesh gate of the yard to its west
        F.box("#5d4a3e", x - .04, x + .04, 0, 2.3, -.3, .38, "FKLR")
    for z in (.1, 1.15, 2.25):
        F.box("#5d4a3e", -2.5, -.1, z, z + .06, -.31, .36, "FKTB")
    if not K.FAR:
        for j in range(15):
            F.rect("#6d594b", -2.5 + .16 * j, -2.48 + .16 * j, .1, 2.25, .34)
    b.done("almshouse end wall")
    for i, x in ((67, 1), (68, 1), (69, 1), (65, 1), (75, 1), (74, 0), (73, 0), (72, 0), (71, 0), (70, 0), (90, 0)):
        west = i in (67, 68, 69, 75)
        ring = BLD[i][0]
        fe = sorted(sorted(ring, key=lambda p: -p[0] if west or i == 65 else p[0])[:2], key=lambda p: p[1])
        b = B(i, 4.3, red, D=9, fe=[fe[0], fe[-1]], roof=("x", 2.2, tile), y0=ground(-889.5, 752))
        F = b.F
        facade(F, red, 4.3, [R(0.9, 1.15, xs=[0.7], w=0.9, nx=1, nz=2), R(2.8, 1.0, xs=[0.5], w=0.9, nx=1, nz=1), R(0.1, 1.95, xs=[0.24], w=0.85, kind="door", dcol="#2b4f94")])
        if i in (67, 69, 74, 72, 70):
            F.chimney(BR("#94523a"), 0.3, 3.2, 5.6, 9.2 if west else 8.4, 0.9, 0.7, 2)
        b.done("almshouse cottage")
    # the east range's white flank to the car park (the painting on it is left out)
    f = Frame((-882.0, 737.9), (-881.9, 751.0), (-885, 745), ground(-882, 751))
    f.box("#e8e2de", 0, f.W, -1.2, 2.7, 0.06, 0.1, "FKLRT", always=True)
    f.box("#cfc9c3", 0, f.W, 2.7, 2.84, 0.14, 0.16, "FKLRT")
    rail_run([(-894.8, 751.3), (-889.6, 751.6)], 1.0, wall="#e9e7df", wh=0.6)
    rail_run([(-888.2, 751.6), (-882.2, 751.8)], 1.0, wall="#e9e7df", wh=0.6)
    if not K.FAR:
        K.COUNT.append(["almshouse court railings", 0])


def n_113_116():
    cr = RN("#ece2c8")
    def fin(F, b):
        F.pipe(F.W - 0.1, 3.5, 8.6, "#4a4c4c")
    plain(116, 8.7, cr, 3.3, "#93a488", "#93a488", [("d", .9), ("w", 3.2), ("d", .9)], "", "cream house, sage green front", z1=4.1, z2=6.75, h1=1.5, h2=1.25, nx=2, nz=2, wcol="#7d9273", arch="seg",
          mull=5, finish=fin, rear=6.0)
    plain(113, 9.3, BR("#b07a55"), 3.45, "#4f3f4c", "#8c7480", [("d", .8), ("w", 1.9), ("d", .8), ("w", 1.7)], "ACCOUNTANTS", "Georgian brick, plum front", n=3, z1=4.05, h1=1.85, z2=7.0, h2=1.05, w=1.15, nx=2, nz=3,
          ink="#2a3a6a", trim="#24483a", dcol="#6d4a5e", head_="wedge", hcol="#b98a5e", rear=7.0)
    red, st = BR("#b5603f"), "#e2d9c6"
    H = 10.8
    b = B(114, H, red, D=9, rear=8.0)
    F = b.F
    W = F.W
    facade(F, red, H, [R(4.7, 2.0, xs=[0.5], w=3.4, nx=0, nz=1, mull=(0.33, 0.67), head="sur", hcol=st), R(4.7, 1.8, xs=[0.13, 0.87], w=1.0, head="lin", hcol=st),
                       R(8.0, 1.5, xs=[0.13, 0.42, 0.58, 0.87], w=1.0, head="lin", hcol=st)], zb=3.6, bands=[(4.35, .22, st), (5.6, .12, st), (6.9, .22, st, .06), (8.7, .12, st), (9.8, .2, st, .05)])
    k = "#33423f"
    shop(F, 3.85, k, "#22282a", [("d", 1.0), ("w", 2.8), ("d", 1.1)], "DANCE STUDIO", "#d9d5c8", trim="#3d4f4b", size=0.32, wall=red, riser=0.8, lights=0, mull=0, base=-0.6)
    if not K.FAR:                                         # the round-arched window with its spokes
        z0, r = 1.5, 1.0
        cx = W * 0.49
        for j in range(9):
            a = math.pi * j / 8
            F.beam("#5d6f69", (cx + 0.3 * math.cos(a), -0.02, z0 + 0.3 * math.sin(a)), (cx + r * 1.25 * math.cos(a), -0.02, z0 + r * math.sin(a)), 0.05)
        for rr in (0.3, 1.0):
            p = [(cx + rr * 1.25 * math.cos(math.pi * j / 10), z0 + rr * math.sin(math.pi * j / 10)) for j in range(11)]
            for a, c in zip(p, p[1:]):
                F.beam("#5d6f69", (a[0], -0.02, a[1]), (c[0], -0.02, c[1]), 0.07)
        for x in (0.2, W - 0.2):
            F.box(k, x - 0.18, x + 0.18, 3.0, 3.85, 0.4)
    corn(F, 0, W, H, st, 0.3)
    b.done("dance studio, red brick and stone")
    H = 11.4
    b = B(115, H, red, D=9, rear=6.5, fe=[(-769.7, 736), (-764.7, 734.9), (-762.3, 734.3), (-761.7, 734.1)])
    F = b.F
    W = F.W
    b.fr[1:] = []
    facade(F, red, H, [R(4.95, 1.75, xs=[0.27, 0.73], w=2.3, nx=0, mull=(.27, .73), head="cped", hcol="#efece4"), R(8.6, 1.4, xs=[0.27, 0.73], w=2.0, nx=0, mull=(.3, .7), head="lin", hcol="#efece4")], zb=3.9)
    gt = ("s2_glaze", "#55635b")
    facade(F, gt, 3.4, [R(0.8, 1.95, xs=[0.2, 0.81], w=2.1, nx=0, nz=0, lit=True, sill="#efece4"), R(0.08, 2.35, xs=[0.53], w=1.05, kind="door", dcol="#1c1d1e", glazed=0.7)])
    F.box("#c02a36", 0.35, W - 0.35, 3.3, 4.2, 0.3, always=True)
    F.text("SUPPER CLUB", W * 0.45, 3.78, 0.32, 0.5, "#f0e6d0", W * 0.6)
    for x in (0.02, W - 0.36):
        F.box("#efece4", x, x + 0.34, 3.0, 4.5, 0.42)
        F.box("#efece4", x - 0.03, x + 0.37, 4.35, 4.55, 0.55)
    if not K.FAR:
        for x in (0.2, 0.81):
            m = W * x
            poly(F, "#46524c", [(m - .9, .35), (m, .08), (m + .9, .35), (m, .62)], 0.02, 0.02)
        F.box("#c02a36", W * .5 - .06, W * .5 + .06, 4.5, 6.1, 1.0, -0.3)
    e = [p for p in b.fp if F.loc(p)[0] > W * 0.6 and F.loc(p)[1] > 4]
    q = max(e, key=lambda p: F.loc(p)[0])
    a = F.game(W, 0, 0)
    f = Frame((a[0], a[2]), q, (-769, 728), b.y0)                 # white east flank to the car park
    f.rect(RN("#e9e7e0"), 0, f.W, -0.8, H, -0.03)
    corn(F, 0, W, H, "#efece4", 0.3)
    F.chimney(red, W * 0.9, 5.0, H, H + 1.8, 0.7, 1.4, 4)
    b.done("restaurant, carved white pediments")


def slab():
    """Anchorage House: eleven storeys, end on to the street"""
    red, wh = BR("#a8573d"), "#e4e3dd"
    y = 6.1
    b = B(59, 1.0, red, D=80, fe=[(-754.1, 656.3), (-743.1, 652.4)], y0=y, low=3.0)
    A, Bp, C, Dp = (-754.1, 656.3), (-743.1, 652.4), (-726.2, 698.6), (-737.0, 703.3)
    H, FL = 32.2, 2.86
    ins = (-740, 678)
    K.body(red, [A, Bp, C, Dp], y - 3, y + H, skip=[(A, Bp), (Bp, C), (C, Dp), (Dp, A)], cap="s2_flat")
    if not K.FAR:
        SOLID.append(["ring", [A, Bp, C, Dp], y - 3, y + H])
    for p, q, n, end in ((A, Bp, 3, False), (Bp, C, 15, False), (Dp, A, 15, False), (C, Dp, 0, True)):
        f = Frame(p, q, ins, y)
        W = f.W
        f.rect(red, 0, W, -3, H)
        for s in range(12):
            z = 0.55 + s * FL * 0.995
            f.box(wh, 0, W, z - 0.16, z + 0.16, 0.05, faces="FTB", always=True)
            if s == 11:
                continue
            if end:                                            # the street end: a slit and a two-light window on every floor
                for x, w in ((0.32, 0.55), (0.86, 1.9)):
                    if x * W + w / 2 > W - 0.1:
                        continue
                    f.rect(wh, W * x - w / 2 - 0.06, W * x + w / 2 + 0.06, z + 0.16, z + FL - 0.17, -0.02)
                    f.rect(("rc_glass", "#ffb060" if K.rng.random() < 0.3 else "#000000"), W * x - w / 2, W * x + w / 2, z + 1.0, z + 2.45, -0.04)
                    if w > 1:
                        f.box(wh, W * x - 0.05, W * x + 0.05, z + 0.95, z + 2.5, 0.07, faces="FLR")
            else:                                              # long sides: windows in a row over brick aprons
                f.rect(wh, 0.4, W - 0.4, z + 0.95, z + 2.5, -0.02)
                for j in range(n):
                    a = 0.4 + (W - 0.8) * j / n
                    f.rect(("rc_glass", "#ffb060" if K.rng.random() < 0.25 else "#000000"), a + 0.08, a + (W - 0.8) / n - 0.08, z + 1.03, z + 2.42, -0.04)
                    if not K.FAR and j % 2:
                        x = a + (W - 0.8) / n * 0.5
                        f.box(wh, x - 0.03, x + 0.03, z + 1.0, z + 2.45, 0.06, faces="FLR")
        f.box(wh, -0.05, W + 0.05, H - 0.1, H + 0.6, 0.12, 0.3, "FKLRT", always=True)
    # white-grey stair tower on the south-east corner, rising over the roof
    f = Frame(Dp, C, ins, y)
    W, t = f.W, RN("#d9d9d4")
    x0, x1 = W * 0.6, W + 0.6
    f.box(t, x0, x1, -3, H + 3.4, 3.4, 0.0, "FKLRT", always=True)
    if not K.FAR:
        SOLID.append(["ring", [tuple(f.game(x, yy, 0)[k] for k in (0, 2)) for x, yy in ((x0, 0), (x1, 0), (x1, -3.4), (x0, -3.4))], y - 3, y + H + 3.4])
        for s in range(12):
            f.box("#c3c3be", x0 - 0.01, x1 + 0.01, 1.8 + s * FL, 1.84 + s * FL, 3.42, -3.3, "FLR")
        for j in range(12):
            f.rect("#4a5258", x0 + 0.02, x0 + 0.5, 2.2 + j * FL, 3.4 + j * FL, -3.42)
    f.box("#5a5d60", x0 + 0.4, x1 - 0.4, H + 3.4, H + 4.4, 2.6, -0.6, "FKLRT", always=True)
    for dx, h in ((0.9, 3.2), (2.1, 2.4)):
        f.cyl("#6a6d70", x0 + dx, -1.6, H + 4.4, H + 4.4 + h, 0.05, n=5)
    # entrance steps and ramp rail
    f.box("#cfccc2", x0 - 4.2, x0, -3, 0.5, 2.6, 0, always=True)
    f.box("#8f9698", x0 - 3.6, x0 - 1.0, 0.5, 2.9, 0.1, always=True)
    f.box(("rc_glass", "#ffb060"), x0 - 3.4, x0 - 1.2, 0.6, 2.7, 0.13, 0.1, "F")
    f.box("#e2e0d8", x0 - 4.0, x0 - 0.6, 2.9, 3.15, 1.8, always=True)
    for j in range(4):
        f.box("#c4c1b7", x0 - 4.2, x0 - 1.0, -3, 0.35 - j * 0.16, 2.9 + j * 0.3, -2.6)
    b.done("Anchorage House, eleven storeys")
    # the low brick building behind, on whose outline the game's old model of the slab stood
    b = B(107, 5.6, BR("#8d5440"), D=60, fe=[(-727, 672.7), (-715.3, 669.4)], y0=4.9, low=2.0)
    for a, c in zip(b.ring, b.ring[1:] + b.ring[:1]):
        L = math.hypot(c[0] - a[0], c[1] - a[1])
        if L < 3.4:
            continue
        g = Frame(a, c, (-723.5, 660.5), b.y0)
        g.rect(BR("#8d5440"), 0, g.W, -0.6, 5.6)
        for z in (0.9, 3.5):
            for j in range(max(1, int(L / 3))):
                pwin(g, L * (j + .5) / max(1, int(L / 3)), z, 1.6, 1.2, nx=1, nz=0)
    K.roof(SL("#5b5654"), None, [(-731.5, 667.5), (-713.2, 670.3), (-713.0, 654.6), (-731.5, 651.5)], b.y0 + 5.6, 2.6, "hip")
    b.done("low brick building behind")


def white_n():
    wt = RN("#ecebe6")
    for i, H, top, c, fas, parts, tx, ink, kw in (
            (106, 8.8, 3.4, "#b4c0cb", "#c3ced6", [("d", .9), ("w", 2.6)], "", "#445566", {"z1": 4.2, "z2": 6.9, "h2": 1.2}),
            (105, 8.9, 3.45, "#22357e", "#7d7fc0", [("w", 2.6), ("d", 1.0)], "FUNERAL DIRECTORS", "#f0eef6", {"mull": 0, "lights": 0}),
            (104, 8.9, 3.5, "#1e2022", "#2a2c2e", [("w", 2.7), ("d", .9)], "LETTINGS", "#cfcfd4", {"mull": 3, "reveal": "#c9bfa4"})):
        plain(i, H, wt, top, c, fas, parts, tx, "white front", ink=ink, sill="#d4c9ae", rear=6.0, **kw)
    H = 9.3
    b = B(103, H, wt, D=9, rear=6.0)
    F = b.F
    W = F.W
    facade(F, wt, H, [R(4.6, 1.6, 3, 0.95, sill="#d4c9ae"), R(7.2, 1.2, 3, 0.95, sill="#d4c9ae")], zb=3.4)
    facade(F, BR("#4b3f3c"), 2.85, [R(0.75, 1.85, xs=[0.62], w=3.0, col="#24282c", nx=2, nz=0, lit=True), R(0.1, 2.3, xs=[0.2], w=1.0, kind="door", dcol="#24282c", glazed=0.6)])
    F.box("#efeeea", 0, W, 2.8, 3.55, 0.16, always=True)
    F.text("CHARTERED SURVEYORS", W * 0.55, 3.2, 0.18, 0.3, "#a8455a", W * 0.6)
    F.rect(wt, 0, W, 3.3, 3.45, 0.0)
    q = max((p for p in b.fp if F.loc(p)[1] > 3), key=lambda p: F.loc(p)[0])
    a = F.game(W, 0, 0)
    f = Frame((a[0], a[2]), q, (-692, 706), b.y0)
    f.rect(RN("#c3b698"), 0, f.W, -0.6, H, -0.03)
    coping(F, 0, W, H)
    b.done("white front, three bays")
    # grey sheet gates of the gap, standing open: the map has a drive through here
    for p, e, m in (((-685.0, 707.5), (-686.1, 704.8), (-690, 706)), ((-679.0, 705.8), (-679.7, 703.0), (-676, 704))):
        g = Frame(p, e, m, ground(-682, 707.5))
        a, c = 0.0, g.W
        g.box("#72787c", a, c, 0.08, 2.5, 0.03, 0.03, "FKLRT", always=True)
        for z in (0.1, 1.3, 2.45, 2.95):
            g.box("#6a5144", a, c, z, z + 0.08, 0.06, 0.03, "FKTB")
        for x in (a, c - 0.08):
            g.box("#6a5144", x, x + 0.08, 0.0, 3.0, 0.06, 0.03, "FKLR")
        if not K.FAR:
            SOLID.append(["wall", p, e, 6.5, 9.7])
    H = 11.7
    b = B(102, H, PT("#eceae4"), D=9, rear=8.5)
    F = b.F
    w4 = PT("#eceae4")
    facade(F, w4, H, [R(4.4, 1.55, 2, 1.0, nx=2, nz=3), R(7.0, 1.3, 2, 1.0, nx=2, nz=3, guard=True), R(9.5, 1.15, 2, 0.95, nx=2, nz=2)], zb=3.4)
    shop(F, 3.7, "#2f8a45", "#2f8a45", [("d", .9), ("w", 2.4), ("d", .9)], "", trim="#2a7d3e", mull=2, lights=0, wall=w4, riser=0.85, goods=["#d8d4cc"])
    F.dentils("#2a7d3e", 0.1, F.W - 0.1, 3.4, 0.22, 0.12, 0.08, 0.2)
    if not K.FAR:
        F.hanging(F.W * 0.55, 6.4, 0.4, 0.6, 0.5, "#3a3a3a")
        for x in (.12, .5, .88):
            for z in (6.4, 8.9):
                F.box("#3a3c3e", F.W * x - .08, F.W * x + .08, z, z + .16, 0.03)
    coping(F, 0, F.W, H)
    b.done("white brick, bright green front")
    H = 9.4
    red = BR("#b0593c")
    b = B(101, H, red, D=9, rear=7.0)
    F = b.F
    facade(F, red, H, [R(4.35, 1.65, xs=[0.16, 0.84], w=0.95, nx=0, head="wedge", hcol="#c47350"), R(4.35, 1.65, xs=[0.5], w=2.0, nx=0, mull=(.28, .72), head="wedge", hcol="#c47350"), R(7.0, 1.25, xs=[0.16, 0.84], w=0.95, nx=0, head="wedge", hcol="#c47350"),
                       R(7.0, 1.25, xs=[0.5], w=2.0, nx=0, mull=(.28, .72), head="wedge", hcol="#c47350")] , zb=3.4)
    shop(F, 3.7, "#4c2226", "#4c2226", [("d", .9), ("w", 2.6), ("w", 1.8)], "LOANS & SAVINGS", "#d8c08a", trim="#5a292d", wall=red, riser=0.8)
    F.pipe(0.12, 0.2, 8.8, "#eceae4")
    corn(F, 0, F.W, H, "#b86444", 0.25, True)
    b.done("orange-red brick, maroon front")
    brown_brick()


def corner80s():
    br, dk, tl = BR("#7a5444"), "#4a332a", TL("#6e655a")
    b = B(99, 6.0, br, D=9, rear=5.0, cuts=(0.45,), y0=ground(-652, 700.5))
    f, F = b.fr
    y = b.y0
    W = f.W
    # the taller west part
    HH = 8.9
    f.f(br, [(0, 0, 6), (0, 9, 6), (0, 9, HH), (0, 0, HH)][::-1])
    f.f(br, [(W, 0, 6), (W, 9, 6), (W, 9, HH), (W, 0, HH)])
    f.f(br, [(W, 9, 6), (0, 9, 6), (0, 9, HH), (W, 9, HH)])
    g = lambda F_, x, yy: tuple(F_.game(x, yy, 0)[k] for k in (0, 2))
    K.roof(tl, br, [g(f, 0, 0), g(f, W, 0), g(f, W, 9), g(f, 0, 9)], y + HH, 2.4, "x", over=0.4)
    K.roof(tl, br, [g(F, 0, 0), g(F, F.W, 0), g(F, F.W, 9), g(F, 0, 9)], y + 6.0, 1.9, "x", over=0.45)
    ops = facade(f, br, HH, [R(3.6, 4.6, xs=[0.2], w=1.9, col=dk, nx=1, nz=4), R(0.4, 2.3, xs=[0.38], w=W * .6, col=dk, nx=3, nz=0, lit=True), R(.08, 2.45, xs=[.84], w=1.2, kind="door", dcol="#4a332a", glazed=.75)])
    ops = facade(F, br, 6.0, [R(3.6, 1.7, xs=[0.68], w=3.6, col=dk, nx=3, nz=1), R(0.4, 2.3, xs=[0.45], w=6.2, col=dk, nx=5, nz=0, lit=True)])
    def tbay(F_, cx, w, z0, z1, out, rise):
        F_.box(dk, cx - w / 2, cx + w / 2, z0, z1, out, 0, "FLRTB", always=True)
        n = max(1, round((z1 - z0) / 2.6))
        for j in range(n):
            a = z0 + (z1 - z0) * j / n + 0.35
            for k in range(3):
                x = cx - w / 2 + 0.12 + (w - 0.24) * (k + 0.5) / 3
                F_.rect(("rc_glass", "#ffb060" if k == 1 else "#000000"), x - w / 6 + 0.08, x + w / 6 - 0.08, a, a + (z1 - z0) / n - 0.55, -out - 0.01)
        a, c = cx - w / 2 - 0.35, cx + w / 2 + 0.35
        F_.f("#e4dfd2", [(cx - w / 2, -out, z1), (cx + w / 2, -out, z1), (cx, -out, z1 + rise)])
        yy, o = 1.6, out + 0.3
        F_.f(tl, [(a, yy, z1 - 0.2), (a, -o, z1 - 0.2), (cx, -o, z1 + rise + 0.1), (cx, yy, z1 + rise + 0.1)])
        F_.f(tl, [(c, -o, z1 - 0.2), (c, yy, z1 - 0.2), (cx, yy, z1 + rise + 0.1), (cx, -o, z1 + rise + 0.1)])
        F_.beam(dk, (a, -o, z1 - 0.28), (cx, -o, z1 + rise + 0.02), 0.2, 0.08)
        F_.beam(dk, (c, -o, z1 - 0.28), (cx, -o, z1 + rise + 0.02), 0.2, 0.08)
    tbay(f, W * 0.68, 2.6, 3.1, 8.9, 0.7, 1.6)
    tbay(F, F.W * 0.2, 2.6, 3.1, 5.9, 0.8, 1.5)
    F.box(dk, F.W * 0.42, F.W * 0.42 + 0.0, 3, 3.2, 0.1)
    F.text("RIVERSIDE LEARNING", F.W * 0.5, 2.95, 0.03, 0.26, "#e8dfc6", 4.0)
    # the single-storey end with its round window
    e = Frame((-644.8, 697.2), (-639.0, 692.1), (-648, 690), y)
    e.box(br, -0.2, e.W, -1.0, 2.9, 0.02, 0.3, "FKLRT", always=True)
    if not K.FAR:
        e.disc(dk, e.W * 0.4, 1.7, 0.85, 0.85, 0.06, 18)
        e.disc(("rc_glass", "#ffb060"), e.W * 0.4, 1.7, 0.7, 0.7, 0.08, 18)
        for s in (-1, 1):
            e.beam(dk, (e.W * .4 - .7, -.1, 1.7 + s * .2), (e.W * .4 + .7, -.1, 1.7 + s * .2), 0.04)
    K.roof(tl, None, [(-645.6, 698.0), (-637.8, 691.6), (-639.5, 685.0), (-647.0, 688.0)], y + 2.9, 1.5, "hip")
    b.done("1980s corner block")


def bank():
    """the corner bank building: rusticated stone below, brick above, mansard and stone turret"""
    st, red, sl = RN("#d8cdb4"), BR("#a9553a"), SL("#565a60")
    y = ground(-619.5, 695.6)
    H = 9.2
    ring = [(-622.8, 676.9), (-621.4, 692.7), (-619.2, 694.4), (-615.8, 694.1), (-618.6, 672.5)]
    b = B(98, 0.6, st, D=60, fe=[(-621.4, 692.7), (-619.2, 694.4), (-615.8, 694.1)], y0=y, low=2.5)
    if not K.FAR:
        SOLID.append(["ring", ring, y, y + H])
    K.body(red, ring, y, y + H, skip=[(ring[0], ring[1]), (ring[1], ring[2]), (ring[2], ring[3])])
    sS, cr, hs = Frame(ring[0], ring[1], (-618, 684), y), Frame(ring[1], ring[2], (-618, 684), y), Frame(ring[2], ring[3], (-618, 684), y)
    rust = [(z, 0.035, "#a89e88") for z in (0.55, 1.0, 1.45, 1.9, 2.35, 2.8, 3.25, 3.7)]
    for F, n in ((sS, 5), (hs, 1)):
        W = F.W
        facade(F, st, 4.2, [R(1.0, 1.7, n, 1.5 if n > 1 else 1.4, arch="round", nx=1, nz=1, col="#ece8dc", sill="#cfc4aa")], bands=rust)
        facade(F, red, H, [R(5.1, 2.1, n, 1.15, nx=2, nz=3, head="sur", hcol="#ddd3bb", vkey="#ddd3bb")], zb=4.2)
        F.box("#ddd3bb", 0, W, 4.15, 4.6, 0.16, always=True)
        for x in [W * j / n for j in range(n + 1)]:
            F.quoins("#ddd3bb", min(max(x, 0.0), W), 4.6, H - 0.7, 1 if x < W - 0.1 else -1, 0.05, 0.4, 0.28)
        corn(F, 0, W, H, "#ddd3bb", 0.45, True)
    W = cr.W
    facade(cr, st, H, [R(0.35, 2.5, xs=[0.5], w=1.35, kind="door", dcol="#2f2a26", glazed=0.6, leaves=2), R(5.1, 2.1, xs=[0.5], w=1.15, nx=2, nz=3, head="sur", hcol="#e2d9c3")], bands=rust)
    poly(cr, "#e2d9c3", [(W / 2 - 1.3, 3.25), (W / 2 + 1.3, 3.25), (W / 2, 4.0)], 0.4, 0.4)
    cr.box("#e2d9c3", W / 2 - 1.3, W / 2 + 1.3, 3.05, 3.27, 0.4)
    corn(cr, -0.2, W + 0.2, H, "#ddd3bb", 0.45, True)
    # mansard and dormers
    hi = [(-622.8, 676.9), (-621.4, 692.7), (-615.8, 694.1), (-618.6, 672.5)]
    ins = [(-621.4, 677.9), (-620.2, 691.7), (-616.9, 692.4), (-618.9, 674.4)]
    P = K.wpt
    for j in range(4):
        k = (j + 1) % 4
        K.face(sl, [P(*hi[j], y + H), P(*hi[k], y + H), P(*ins[k], y + H + 2.5), P(*ins[j], y + H + 2.5)])
    K.face("s2_flat", [P(*q, y + H + 2.5) for q in ins])
    for F, n in ((sS, 5), (hs, 1)):
        for j in range(n):
            x = F.W * (j + 0.5) / n
            F.box("#ddd3bb", x - 0.75, x + 0.75, H, H + 1.95, -0.3, 1.6, "FLRT", always=True)
            pwin(F, x, H + 0.3, 1.0, 1.35, y=0.3)
            poly(F, "#ddd3bb", [(x - 0.85, H + 1.95), (x + 0.85, H + 1.95), (x, H + 2.35)], -0.2, 0.2)
    # the octagonal turret
    # a plain stone drum with a small dark arched opening in each face, and a cap
    c, t = (cr.W / 2, 0.9), math.pi / 8
    sn = "#dcd2ba"
    for z0, z1, r0, r1 in ((-.1, .5, 1.3, 1.2), (.5, .65, 1.35, 1.3), (.65, 2.0, 1.05, 1.02), (2.0, 2.2, 1.02, 1.3), (2.2, 2.4, 1.3, 1.3), (2.4, 2.75, 1.05, .8), (2.75, 3.1, .5, .3)):
        cr.cyl(sn if z1 < 2.5 else "#cfc4aa", c[0], c[1], H + z0, H + z1, r0, r1, 8, always=True, turn=t)
    for j in range(8):
        a = j * math.pi / 4
        q = [(c[0] + .985 * math.cos(a) - s * math.sin(a), c[1] + .985 * math.sin(a) + s * math.cos(a)) for s in (-.17, .17)]
        m = (c[0] + .985 * math.cos(a), c[1] + .985 * math.sin(a))
        cr.f("#33343a", [(*q[0], H + .95), (*q[1], H + .95), (*q[1], H + 1.7), (*m, H + 1.92), (*q[0], H + 1.7)])
    for x in (0.12, 0.88):
        cr.box("#ddd3bb", W * x - 0.14, W * x + 0.14, 0, 3.05, 0.18)
    sS.chimney(red, 0.6, 1.2, H + 1.5, H + 4.0, 0.8, 1.2, 4)
    b.done("corner bank building")


def ne_rest():
    wt = RN("#eeece6")
    def balcony(F, b):
        F.railing(0.1, F.W - 0.1, 4.55, 0.95, 0.6)
    plain(97, 9.5, wt, 3.7, "#33363a", "#3f4246", [("w", 1.5), ("d", 1.0), ("w", 1.5)], "CAFE BAR", "white, iron balcony", w=1.0, z1=4.7, h1=2.0, z2=7.6, h2=1.35, nx=1, nz=2, finish=balcony, rear=8.0, lights=0, riser=0.3)
    # black-and-white timber frame
    dk, wh = "#26241f", RN("#eeebe0")
    H = 8.6
    b = B(96, H, wh, D=8, rear=7.0, roof=("y", 3.6, TL("#6a5240"), 0.45))
    F = b.F
    W = F.W
    F.rect(wh, 0, W, 3.2, H)
    F.box(wh, 0, W, 3.7, H, 0.35, faces="FLRB", always=True)
    y = -0.35
    pwin(F, W / 2, H + 0.7, 1.3, 1.1, dk, nx=2, nz=1, y=-0.02)
    if not K.FAR:
        for z in (3.7, 5.95, 6.25, H - 0.18):
            F.box(dk, 0, W, z, z + 0.18, 0.4, 0, "FT")
        for j in range(8):
            x = 0.09 + (W - 0.18) * j / 7
            F.box(dk, x - 0.08, x + 0.08, 3.7, H, 0.39, 0, "FLR")
        for a, c in ((0.1, 1.5), (W - 0.1, W - 1.5)):
            F.beam(dk, (a, -0.4, 4.0), (c, -0.4, 5.9), 0.15, 0.05)
            F.beam(dk, (c, -0.4, 6.4), (a, -0.4, 8.3), 0.15, 0.05)
        for a in (0.0, W):
            F.beam(dk, (a, -0.38, H - 0.2), (W / 2, -0.38, H + 3.2), 0.22, 0.06)
        F.beam(dk, (W / 2, -0.03, H + 1.9), (W / 2, -0.03, H + 3.3), 0.16, 0.05)
    q = Frame(*[tuple(F.game(x, y, 0)[k] for k in (0, 2)) for x in (0, W)], tuple(F.game(W / 2, 4, 0)[k] for k in (0, 2)), b.y0)
    bay(q, W / 2, 2.5, 0.6, [(4.45, 1.3)], "#eeebe2", 4.1, 5.85, nx=2)
    for x in (0.2, 0.5, 0.8):
        pwin(q, W * x, 6.75, 1.0, 1.25, "#eeebe2", nx=2, nz=2, y=-0.05)
    shop(F, 3.7, "#1d1e20", "#4a9fae", [("w", 1.7), ("d", 1.0), ("w", 1.7)], "TEA ROOMS", "#3a2f58", wall=wh, riser=0.5, trim="#24262a", mull=2)
    b.done("timber-framed house")
    # red brick with broad white surrounds and arched dormers
    red, st = BR("#a9553d"), "#eeeae0"
    H = 10.6
    b = B(95, H, red, D=9, rear=7.5, roof=("mansard", 3.2, SL("#5c5d62"), 0))
    F = b.F
    W = F.W
    facade(F, red, H, [R(4.9, 2.1, 3, 2.3, nx=0, nz=1, mull=(.5,), head="sur", hcol=st), R(8.1, 1.6, 3, 2.1, nx=0, nz=1, mull=(.5,), head="sur", hcol=st)], zb=4.0, bands=[(7.45, .3, st, .12)])
    for j in range(3):
        x = W * (j + .5) / 3
        F.box(st, x - 1.45, x + 1.45, 7.05, 7.3, 0.2)
        F.box(st, x - 0.85, x + 0.85, H, H + 1.5, -0.3, 1.5, "FLR", always=True)
        pwin(F, x, H + 0.25, 1.2, 1.2, y=0.3)
        p = [(x + 0.95 * math.cos(math.pi * t / 8), H + 1.5 + 0.5 * math.sin(math.pi * t / 8)) for t in range(9)]
        poly(F, st, p, -0.2, 1.4)
    F.railing(W / 2 - 1.4, W / 2 + 1.4, 4.75, 0.5, 0.35)
    corn(F, 0, W, H, st, 0.4, True)
    k = "#4a4e53"
    shop(F, 3.1, k, k, [("w", 3.0), ("w", .6), ("d", 1.7), ("w", .6), ("w", 3.0)], "", trim="#555a60", wall=red, riser=0.95, lights=0, goods=["#e2e0da", "#c9d3cf"], fh=0.2)
    F.box("#d9d9d6", 0.05, W - 0.05, 3.05, 4.15, 0.3, always=True)
    F.text("DENTAL CARE", W * 0.5, 3.62, 0.32, 0.5, "#7f9a4a", W * 0.5)
    b.done("red brick, white surrounds")
    # orange-brown brick with one big gable
    br = BR("#a5633f")
    H = 7.0
    b = B(94, H, br, D=9.5, rear=6.5, roof=("x", 4.6, TL("#6e4d3a")))
    F = b.F
    W = F.W
    bk = "#1f2123"
    facade(F, br, H, [R(4.5, 1.75, 4, 1.0, nx=1, nz=3, col=bk, sill="#8a5236")], zb=3.6)
    gable(F, W * 0.2, W * 0.8, H, 4.7, "tri", br, "#7d4a32", 0.35, ball=False, wins=[(0, 1.0, 2.0, 1.4)], glass=bk)
    for x in (0.1, 0.9):
        F.box(bk, W * x - 0.65, W * x + 0.65, H - 0.1, H + 1.5, -0.25, 1.8, "FLR", always=True)
        pwin(F, W * x, H + 0.1, 1.1, 1.3, bk, nx=2, nz=2, y=0.22)
        a = [tuple(F.game(W * x + s * 0.85, yy, 0)[k] for k in (0, 2)) for s, yy in ((-1, 0.05), (1, 0.05), (1, 2.6), (-1, 2.6))]
        K.roof(TL("#6e4d3a"), None, a, b.y0 + H + 1.5, 0.6, "hip")
    shop(F, 3.85, "#eceae3", "#eceae3", [("w", 1.6), ("w", 2.6), ("d", 1.0), ("w", 1.0)], "RIVER ROOMS", "#9a8f78", trim="#f2f0ea", wall=br, mull=3, riser=0.45)
    if not K.FAR:
        for j in range(5):
            x = W * (0.12 + 0.19 * j)
            F.beam(bk, (x, -0.1, 4.05), (x, -0.6, 4.2), 0.03)
            F.cyl(bk, x, -0.62, 4.02, 4.2, 0.12, 0.04, 6)
    b.done("orange-brown brick, big gable")
    # the bright blue pair
    red = BR("#b35d3e")
    H = 10.4
    b = B(93, H, red, D=9, rear=7.5, cuts=(0.5,))
    cs = "#e6d9bd"
    for j, F in enumerate(b.fr):
        W = F.W
        facade(F, red, H, [R(8.8, 0.01, 1, 0.02)] if False else [], zb=3.6)
        bay(F, W / 2, 3.2, 0.8, [(4.7, 1.8), (7.7, 1.6)], BR("#b5603f"), 4.1, 9.75, 0.75, "#8a4a35", "#efe8d6", "#f0ece0", head=cs, stripes=[(4.35, .25, cs), (6.6, .3, cs), (7.3, .25, cs), (9.35, .2, cs)])
        gable(F, 0.1, W - 0.1, H, 2.7, "pt", red, cs, stripes=[(0.16, .16, cs), (0.62, .14, cs)], ball=False)
        if not K.FAR:                                         # the small round window in the point
            F.disc(cs, W / 2, H + 1.05, .5, .5, .06, 16, .06)
            F.disc("#a9472f", W / 2, H + 1.05, .42, .42, .07, 16)
            F.disc("#efe8d6", W / 2, H + 1.05, .33, .33, .08, 16)
            F.disc(("rc_glass", "#ffb060"), W / 2, H + 1.05, .26, .26, .09, 14)
        bl = "#2456b8"
        if j == 0:
            shop(F, 3.8, bl, "#1f2224", [("w", 4.0)], "HAIR & BEAUTY", "#d84a6a", trim=bl, wall=red, lights=0, mull=0)
            F.rect("#2b5cc4", 0.35, W - 0.35, 0.05, 2.95, -0.09)
            if not K.FAR:
                for s in range(13):
                    F.rect("#1f479c", 0.35, W - 0.35, 0.2 + s * 0.22, 0.23 + s * 0.22, -0.1)
        else:
            shop(F, 3.8, bl, "#2a62c0", [("w", 1.4), ("d", 1.7), ("w", 1.6)], "CRAFT WORKSHOP", "#f0f2f6", trim=bl, wall=red, lights=0, mull=1)
        coping(F, 0, W, H, cs, 0.14)
    b.done("orange-red pair, blue shops")
    bend_block()


# ================================================================== south side, west to east (left in a front = east)

def flank(b, side, wall, H=None, x0=0.0, rows=(), base=None, D=None):
    """a facade on the side wall of the front block: side "L" or "R" as seen from the street"""
    F = b.F
    x = 0 if side == "L" else F.W
    a = tuple(F.game(x, 0, 0)[k] for k in (0, 2))
    c = [p for p in b.fp if F.loc(p)[1] > 3]
    q = (min if side == "L" else max)(c, key=lambda p: F.loc(p)[0])
    f = Frame(a, q, tuple(F.game(F.W / 2, 3, 0)[k] for k in (0, 2)), b.y0)
    facade(f, wall, H or b.H, list(rows), y=-0.13, t=0.1)
    if base:
        f.rect(base[0], 0, f.W, -0.6, base[1], -0.15)
    return f


def church_centre():
    gr, br = RN("#b9b9b3"), BR("#7a4d3f")
    y = ground(-1148.5, 717.5)
    b = B(9, 3.6, br, D=6.0, rear=3.6, y0=y)
    F = b.F
    W = F.W
    facade(F, gr, 3.6, [R(0.05, 2.4, xs=[0.17, 0.83], w=3.0, kind="shut", dcol="#9b9ea0"), R(0.05, 2.3, xs=[0.5], w=1.5, kind="door", dcol="#8c9093", glazed=0.75, leaves=2)])
    F.box("#e9e9e4", 0, W, 2.6, 3.6, 0.35, always=True)
    F.text("CHURCH CENTRE", W * 0.55, 3.05, 0.37, 0.42, "#9a9a96", W * 0.5)
    F.box("#3a3c3e", W * .93 - .05, W * .93 + .05, 2.72, 3.5, 0.38)
    F.box("#3a3c3e", W * .93 - .2, W * .93 + .2, 3.18, 3.27, 0.38)
    # the set-back upper block with its ribbon window
    q = clip(b.full, F, 5.0, -1)
    g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
    q = [g(0.4, 5), g(W * 0.72, 5), g(W * 0.72, 22), g(0.4, 22)]
    K.body(br, q, y + 3.5, y + 8.6, cap="s2_flat", skip=[(q[0], q[1])])
    f = Frame(q[0], q[1], g(3, 12), y)
    facade(f, gr, 8.6, [R(5.9, 1.3, xs=[0.5], w=f.W - 0.8, nx=6, nz=0, col="#d9dad6")], zb=3.5)
    f.box("#c9c9c3", 0, f.W, 8.45, 8.75, 0.1, 0.3, "FKLRT", always=True)
    if not K.FAR:
        SOLID.append(["ring", q, y, y + 8.6])
    b.done("church centre")


def brick_grocer():
    red = BR("#a05a40")
    H = 9.9
    b = B(0, H, red, D=11, rear=6.4)
    F = b.F
    facade(F, red, H, [R(4.45, 1.35, xs=[.2, .8], w=1.0, arch="round", nx=0, nz=1, stripe=["#8a4630", "#c4785a"], sw=.22), R(4.45, 1.5, xs=[.5], w=1.35, arch="round", nx=2, nz=2, stripe=["#8a4630", "#c4785a"], sw=.24), R(7.4, 1.35, xs=[.2, .5, .8], w=1.0, arch="seg", rise=.12)],
           zb=3.3, bands=[(4.0, .16, "#7d4531", .05), (5.75, .12, "#7d4531", .04), (6.75, .3, "#8b4c36", .06), (9.2, .1, "#7d4531", .05)])
    shop(F, 3.6, "#8fc0cf", "#8fc3d3", [("w", 1.5), ("d", 1.1), ("w", 1.5)], "ASIAN GROCER", "#24404c", size=0.42, wall=red, fh=0.7, lights=0, trim="#a5cdd8")
    corn(F, 0, F.W, H, "#8b4c36", 0.25, True)
    f = flank(b, "L", BR("#94533d"), rows=[R(4.6, 1.1, 3, 0.9), R(7.4, 1.1, 3, 0.9)])
    for x in (0.35, 0.65):
        f.rect("#5a3f33", f.W * x - 1.35, f.W * x + 1.35, 0.0, 2.6, -0.15)
    b.done("dark red brick, pale blue shop")


def corner_offlicence():
    red = BR("#a85439")
    H = 9.7
    b = B(38, H, red, D=13, rear=7.4, cuts=(0.52,))
    ar = "#e3dac6"
    g, f = b.fr            # left (east) unit has the small gable
    for F, gab in ((g, True), (f, False)):
        W = F.W
        facade(F, red, H, [R(4.35, 1.5, 2, 0.95, arch="round", nx=0, nz=1, head="arch", hcol=ar), R(7.35, 1.35, 2, 0.95, nx=0, nz=1, head="lin", hcol=ar)], zb=3.3,
               bands=[(5.72, .1, ar), (6.65, .22, "#8b4431", .05), (9.2, .12, "#8b4431", .05)])
        shop(F, 3.6, "#e9e8e2", "#3f8fc4", [("w", 1.8), ("d", 0.9), ("w", 0.8)], "OFF LICENCE", "#f2f4f4", trim="#f1f0ea", wall=red, lights=0, dcol="#8d9698", goods=["#3f8fc4", "#d8483a", "#e8c24a", "#4a8a4e"])
        corn(F, 0, W, H, "#93492f", 0.18, True)
    gable(g, g.W * 0.12, g.W * 0.88, H, 2.0, "ped", red, "#c9b99a", wins=[], stripes=[(.2, .12, "#8b4431")])
    F = flank(b, "R", red, rows=[R(4.35, 1.5, 3, 0.95, arch="round", nx=0, head="arch", hcol=ar), R(7.35, 1.35, 3, 0.95, nx=0, head="lin", hcol=ar)])
    for p, q in zip(b.full, b.full[1:] + b.full[:1]):            # windows on every floor along the rest of the side street
        (xa, ya), (xb, yb) = b.F.loc(p)[:2], b.F.loc(q)[:2]
        if min(xa, xb) > b.F.W * .5 and abs(yb - ya) > 5 and max(ya, yb) > 8:
            b_ = Frame(p, q, tuple(b.F.game(b.F.W * .3, (ya + yb) / 2, 0)[k] for k in (0, 2)), b.y0)
            n = max(2, int(b_.W / 3.6))
            for z, h in ((1.0, 1.6), (4.35, 1.5), (7.35, 1.35)):
                for j in range(n):
                    if z + h < (H if (ya + yb) / 2 < 13 else 7.2):
                        pwin(b_, b_.W * (j + .5) / n, z, 1.0, h, nx=0, head=ar, y=-.02)
    F.box("#3f8fc4", 0.0, min(5.0, F.W), 2.7, 3.35, 0.28)
    F.box("#e9e8e2", 0.0, min(5.0, F.W), -0.5, 2.7, 0.16)
    for x in (1.2, 3.6):
        F.rect("#4f9ccb", x - 0.95, x + 0.95, 0.7, 2.5, -0.18)
    F.box("#8b4431", 0, F.W, 6.65, 6.87, 0.18)
    corn(F, 0, F.W, H, "#93492f", 0.18, True)
    if not K.FAR:
        f.cyl("#c9b99a", f.W - 0.15, 0.15, H, H + 0.6, 0.1, 0.05, 6)
        f.blob("#c9b99a", f.W - 0.15, 0.15, H + 0.75, 0.16)
    b.done("red-orange corner block")


def parade_b():
    deep, red = PT("#b35d4a"), BR("#a9583d")
    ar = "#e3dac6"
    H = 9.3
    spec = {   # outline: wall, dressing, first floor lights, gable, shop colour, fascia, parts, text, ink
        46: (deep, "#c25a48", 2, None, "#5f7d80", "#6b8a8c", [("w", 1.6), ("d", .9), ("w", 1.2)], "CRAFT BAR", "#e8ece8"),
        47: (deep, "#d9b8a4", 3, ("tri", 1.9, .27), "#26282a", "#2b2d30", [("w", 2.0), ("d", .9), ("w", 1.2)], "SPICE ROOM", "#cfcfcc"),
        48: (deep, "#e9dccb", 3, ("step", 1.7, .15), "#4a4e52", "#55595d", [("w", 1.3), ("d", 1.3), ("w", 1.3)], "PIZZERIA", "#e6e6e2"),
        49: (red, ar, 3, ("dutch", 1.8, .2), "#1f1f22", "#d996ab", [("w", 1.4), ("d", 1.1), ("w", 1.4)], "PARTY EVENTS", "#5a2438"),
        50: (red, ar, 3, ("tri", 1.9, .27), "#e6e4dc", "#e9e8e0", [("w", 1.5), ("d", .9), ("w", 1.5)], "DENTAL PRACTICE", "#5b8a6a"),
        51: (red, ar, 2, ("step", 1.8, .24), "#c22a2a", "#c92b2b", [("w", 1.8), ("d", 1.0), ("w", 1.3)], "GRILL HOUSE", "#f3ead8"),
        52: (red, ar, 3, ("seg", 1.4, .22), "#e2ddcf", "#e3d9c2", [("w", 1.6), ("d", 1.0), ("w", 1.6)], "CURRY GARDEN", "#8a3a30"),
    }
    for i, (wall, dr, n, gb, c, fas, parts, tx, ink) in spec.items():
        b = B(i, H, wall, D=10, rear=7.0)
        F = b.F
        W = F.W
        dk = "#7f3f2c" if wall is red else "#8e2e25"
        if n == 3:
            rows = [R(4.35, 1.65, xs=[.5], w=1.5, arch="seg", rise=.3, nx=0, mull=(.5,), head="arch", hcol=dr), R(4.35, 1.5, xs=[.17, .83], w=.8, arch="seg", rise=.22, nx=0, head="arch", hcol=dr)]
        else:
            rows = [R(4.35, 1.55, 2, 1.0, arch="round", nx=0, head="arch", hcol=dr)]
        if i == 49:
            rows = [R(4.35, 1.75, xs=[.5], w=1.6, nx=0, mull=(.5,), head="lin", hcol=dr), R(4.35, 1.75, xs=[.17, .83], w=.8, nx=0, head="lin", hcol=dr)]
        if i == 52:
            rows = [R(4.35, 1.6, 3, 1.0, arch="seg", rise=.24, nx=0, head="arch", hcol=dr)]
        rows += [R(7.05, 1.65, xs=[.38, .62], w=.9, nx=0, head="lin", hcol=dr)]
        ops = facade(F, wall, H, rows, zb=3.3, bands=[(4.0, .14, dr, .05), (5.7, .1, dr), (6.6, .24, dk, .06), (7.95, .08, dr), (9.0, .1, dk, .06)])
        top = 3.6
        shop(F, top, c, fas, parts, tx, ink, trim=c, wall=wall, riser=0.55, lights=1 if i in (49, 52) else 0, mull=1, fh=0.6)
        if i == 51:
            F.box("#2c5a3c", 0, W, 3.55, 4.2, 0.3)
        if i == 52:
            F.box("#efeee8", 0, W, 3.55, 4.25, 0.2)
        if i == 49 and not K.FAR:
            for x in (.2, .8):
                F.box("#d996ab", W * x - .7, W * x + .7, 2.35, 2.6, 0.12)
        for x in (0.0, W):
            F.box(dr if i > 48 else c, x - 0.12, x + 0.12, 2.7, 3.95, 0.35)
        F.pipe(0.06, 3.6, H - 0.3, "#2a2c2e")
        if gb:
            kind, rise, wd = gb
            gable(F, W * (.5 - wd), W * (.5 + wd), H, rise, kind, wall, dr if i != 47 else "#b85444", stripes=[(.1, .12, dk)], ball=i == 48)
            coping(F, 0, W, H, dk, 0.1)
        else:
            corn(F, 0, W, H, dk, 0.2, True)
        F.chimney(BR("#8b4b35"), 0.1, 5.0, H, H + 2.2, 0.6, 1.3, 4)
        if i == 52:
            flank(b, "L", ST("#b39a60"))
        b.done("red parade, " + tx.lower())
    b2 = None


def synagogue():
    st, dr, sl = ("s2_rough", "#bdb4a0"), "#d8d0bd", SL("#575b62")
    cap = dict(sill=dr)
    y = ground(-1034, 747.0) + 0.55
    # the mapped outline carries the skip; the parts are placed on it by its own street wall
    b = B(43, 1.2, st, D=2.0, y0=y, rear=1.0)
    F = b.F
    W = F.W                                      # 15.1 m, left = east
    g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
    def block(x0, x1, y0, y1, H, mat=st, roofk=None, skipf=True):
        q = [g(x0, y0), g(x1, y0), g(x1, y1), g(x0, y1)]
        K.REAR = None
        f = Frame(q[0], q[1], g((x0 + x1) / 2, y1), y)
        K.body(mat, q, y - 2.0, y + H, skip=[(q[0], q[1])], cap=None if roofk else "s2_flat")
        if roofk:
            K.roof(roofk[2], None, q, y + H, roofk[1], roofk[0], over=0.2)
        if not K.FAR:
            SOLID.append(["ring", q, y - 2, y + H])
        return f
    # hall: gabled, with the rose window
    f = block(2.6, 10.6, 5.2, 20.0, 6.2, roofk=("y", 4.0, sl))
    w = f.W
    f.rect(st, 0, w, -2, 6.2)
    f.f(st, [(0, 0, 6.2), (w, 0, 6.2), (w / 2, 0, 10.2)])
    for s in (0, 1):
        f.beam(dr, ((0, w)[s], -0.05, 6.15), (w / 2, -0.05, 10.3), 0.34, 0.25, always=True)
    if not K.FAR:
        f.disc(dr, w / 2, 7.1, 1.55, 1.55, 0.14, 24, 0.14)
        f.disc("#8f8a7c", w / 2, 7.1, 1.25, 1.25, 0.15, 24)
        f.disc(("rc_glass", "#ffb060"), w / 2, 7.1, 0.36, 0.36, 0.17, 12)
        for j in range(8):
            a = math.pi * j / 4 + math.pi / 8
            f.disc(("rc_glass", "#ffb060" if j % 3 else "#d06040"), w / 2 + 0.8 * math.cos(a), 7.1 + 0.8 * math.sin(a), 0.27, 0.27, 0.17, 10)
        f.blob(dr, w / 2, 0, 10.7, 0.22)
        f.cyl(dr, w / 2, 0, 10.2, 10.6, 0.14, 0.08, 6)
    # tower on the west side of the front
    t = block(10.4, 14.4, 1.9, 5.9, 9.2)
    tw = t.W
    tsides = [t] + [Frame(g(*a), g(*c), g(12.4, 3.9), y) for a, c in (((10.4, 5.9), (10.4, 1.9)), ((14.4, 1.9), (14.4, 5.9)), ((14.4, 5.9), (10.4, 5.9)))]
    for j, q in enumerate(tsides):
        yy = 0.0 if j == 0 else -0.04
        facade(q, st, 9.2, [R(5.0, 1.9, xs=[.35, .65], w=.85, arch="round", nx=0, nz=1, col="#6a6258", head="arch", hcol=dr, sill=dr)], y=yy)
        for x in (0.0, q.W):
            q.box(dr, x - 0.28, x + 0.28, -1.5, 8.6, 0.12 - yy, 0, "FLR")
        for z in (4.4, 8.4):
            q.box(dr, -0.1, q.W + 0.1, z, z + 0.25, 0.16 - yy, always=True)
        q.dentils(dr, 0.0, q.W, 8.65, 0.26, 0.3, 0.22, 0.42)
        q.box(dr, -0.3, q.W + 0.3, 8.95, 9.3, 0.32, 0.1, "FKLRTB", always=True)
        # gablet on each face, then the short spire
        q.f(st, [(q.W * .22, 0.05, 9.3), (q.W * .78, 0.05, 9.3), (q.W * .5, 0.05, 11.7)])
        for s in (.22, .78):
            q.beam(dr, (q.W * s, 0.02, 9.3), (q.W * .5, 0.02, 11.8), 0.2, 0.14)
        q.f(sl, [(0.1, 0.12, 9.3), (q.W - 0.1, 0.12, 9.3), (q.W / 2, q.W / 2, 16.2)])
        if not K.FAR:
            q.rect("#3c3a35", q.W * .5 - .28, q.W * .5 + .28, 9.5, 10.3, 0.03)
    t.cyl(dr, tw / 2, tw / 2, 15.9, 17.0, 0.12, 0.03, 6)
    # porch: round arches on red-brown columns under a gablet with an inscription panel
    p = block(5.0, 10.4, 2.3, 5.4, 4.3, roofk=None)
    pw = p.W
    arches = [Op(pw * .16, 1.1, 0.2, 2.5, "round"), Op(pw * .5, 1.8, 0.2, 2.75, "round"), Op(pw * .84, 1.1, 0.2, 2.5, "round")]
    p.wall(st, 0, pw, -1.8, 4.3, arches, t=0.5, reveal=dr)
    col = "#a0402f"
    if not K.FAR:
        for o in arches:
            p.arch_band(dr, o, 0.24, 0.06, foot=False)
            p.rect("#3a3733", o.x0, o.x1, o.z0, o.top, 1.2)
        p.door(Op(pw * .5, 1.7, 0.2, 3.2), "#24282a", 1.1, leaves=2, glazed=.8)
        for x in (pw * .03, pw * .29, pw * .34, pw * .66, pw * .71, pw * .97):
            p.cyl(col, x, -0.2, 0.65, 2.45, 0.2, 0.19, 10)
            p.box(dr, x - .24, x + .24, 2.45, 2.75, 0.44)
            p.box(dr, x - .24, x + .24, 0.2, 0.65, 0.44)
    p.box(dr, -0.1, pw + 0.1, 4.1, 4.4, 0.25, 0.1, "FKLRTB", always=True)
    p.f(st, [(pw * .22, -0.02, 4.4), (pw * .78, -0.02, 4.4), (pw * .5, -0.02, 6.1)])
    p.f(st, [(pw * .78, 0.4, 4.4), (pw * .22, 0.4, 4.4), (pw * .5, 0.4, 6.1)])
    for s in (.2, .8):
        p.beam(dr, (pw * s, 0.15, 4.4), (pw * .5, 0.15, 6.25), 0.22, 0.6)
    if not K.FAR:
        o = Op(pw * .5, 1.7, 4.55, 0.45, "seg", 0.35)
        p.pane("#e9e6da", o, -0.06)
    for s in range(4):
        p.box("#bdb7a7", pw * .5 - 1.4 - s * .1, pw * .5 + 1.4 + s * .1, -1.8, 0.2 - s * .17, 0.35 + s * 0.32)
    # low arcaded wing on the left
    q = block(0.0, 5.0, 2.8, 6.4, 3.3)
    qw = q.W
    ops = facade(q, st, 3.3, [R(0.9, 1.2, 3, 1.1, col="#4a4a46", nx=2, nz=3, sill=dr)])
    if not K.FAR:
        for j in range(3):                       # blank arches over square lights, on red columns
            q.arch_band(dr, Op(qw * (j + .5) / 3, 1.15, .9, 1.35, "round"), .2, .07, foot=False)
        for x in [qw * j / 3 for j in range(4)]:
            x = min(max(x, .2), qw - .2)
            q.cyl(col, x, -0.14, 0.9, 2.05, 0.18, 0.17, 8)
            q.box(dr, x - .22, x + .22, 2.05, 2.25, .34)
            q.box(dr, x - .22, x + .22, .7, .9, .34)
    q.box(dr, -0.1, qw + 0.1, 3.15, 3.42, 0.2, 0.1, "FKLRTB", always=True)
    q.f(st, [(qw * .55, 0.0, 3.42), (qw, 0.0, 3.42), (qw * .78, 0.0, 4.6)])
    for s in (.53, 1.0):
        q.beam(dr, (qw * s, 0.0, 3.4), (qw * .78, 0.0, 4.7), 0.18, 0.2)
    b.done("Chatham Memorial Synagogue")
    # the 1960s annex with its folded roof (not mapped): next to it, left as seen
    K.REAR = None
    n0 = K.tris()
    a0, a1 = g(-11.6, 3.4), g(-0.4, 3.4)
    f = Frame(a0, a1, g(-6, 8), y)
    w, wt, D = f.W, "#e6e5de", 7.0
    qd = [a0, a1, g(-0.4, 3.4 + D), g(-11.6, 3.4 + D)]
    K.body(BR("#7a5243"), qd, y - 2, y + 3.0, skip=[(a0, a1)])
    if not K.FAR:
        SOLID.append(["ring", qd, y - 2, y + 3.2])
    facade(f, wt, 1.0, [], zb=-2)
    n = 5
    for j in range(n):
        x0, x1 = w * j / n, w * (j + 1) / n
        m = (x0 + x1) / 2
        f.wall(wt, x0, x1, 1.0, 3.0, [Op(m, x1 - x0 - .22, 1.12, 1.6)], t=0.08)
        if not K.FAR:
            f.sash(Op(m, x1 - x0 - .22, 1.12, 1.6), wt, 1, 0, None, t=0.08, lit=j % 2 == 0)
        f.f("#5a3a2c", [(x0 + .1, 0.05, 3.0), (x1 - .1, 0.05, 3.0), (m, 0.05, 3.85)])
        f.beam(wt, (x0, -0.12, 3.0), (m, -0.12, 4.0), 0.2, 0.3, always=True)
        f.beam(wt, (m, -0.12, 4.0), (x1, -0.12, 3.0), 0.2, 0.3, always=True)
        f.f("#8d8f8f", [(x0, D, 3.1), (x0, -0.2, 3.1), (m, -0.2, 4.12), (m, D, 4.12)])
        f.f("#8d8f8f", [(x1, -0.2, 3.1), (x1, D, 3.1), (m, D, 4.12), (m, -0.2, 4.12)])
        f.f(BR("#7a5243"), [(x1, D, 3.0), (x0, D, 3.0), (m, D, 4.0)])
    if not K.FAR:
        K.COUNT.append(["annex with the folded roof (not mapped)", K.tris() - n0])
    # stone piers, low wall and old railings along the pavement
    n0 = K.tris()
    y2 = y - 0.55
    xs = [-12.2, -7.4, -0.2, 5.6, 9.4, 14.6]
    FRONTS.append((g(-12.6, -0.3), g(14.9, -0.3)))
    for j, x in enumerate(xs):
        c = g(x, -0.25)
        pier(c[0], c[1], 1.75, 0.6, RN("#c9bfab"), y=ground(*c))
        if j and j != 4:
            rail_run([g(xs[j - 1] + .3, -0.25), g(x - .3, -0.25)], 1.0, wall=RN("#aba18d"), wh=0.4, gap=0.17)
    if not K.FAR:
        K.COUNT.append(["synagogue's piers and railings", K.tris() - n0])


def dentist():
    st, red = ST("#c0a263"), BR("#b0603f")
    H = 6.9
    b = B(62, H, st, D=20, rear=5.0, roof=("hip", 1.4, TL("#7a6a5c"), 0.15))
    F = b.F
    W = F.W
    rr = dict(stripe=["#b0603f", "#a5552f"], sw=.24)
    facade(F, st, H, [R(4.0, 1.5, 2, 1.0, arch="seg", rise=.14, **rr), R(1.0, 1.75, xs=[.42], w=1.15, arch="seg", rise=.16, **rr)], bands=[(3.3, .3, red), (6.5, .14, red, .05)])
    if not K.FAR:
        for x in (.12, .78):
            F.rect("#e2e8ea", W * x - .5, W * x + .7, 0.8, 2.9, -0.03)
    f = flank(b, "R", st, rows=[R(4.0, 1.4, 3, .95, arch="seg", rise=.14), R(1.0, 1.6, 3, 1.0, arch="seg", rise=.14)])
    f.rect(red, 0, f.W, 3.3, 3.6, -0.15)
    f.box("#e9e7df", 0.8, 3.6, 3.7, 4.4, 0.2)
    f.text("DENTAL PRACTICE", 2.2, 4.05, 0.22, 0.24, "#33383c", 2.4)
    flank(b, "L", st, rows=[R(4.0, 1.4, 4, .95, arch="seg", rise=.14)])
    for j in range(3):
        F.chimney(st, W * .5, 3 + j * 5.0, H + .6, H + 2.1, .8, 1.2, 5)
    b.done("yellow stock dental practice")
    if not K.FAR:       # shrubs by the west side, the dwarf wall, gate and timber fence of the bank
        for j in range(40):
            if j < 14:
                bush(F, W + .7 + K.rng.random() * 1.5, 0.6 + K.rng.random() * 2.6, .5 + K.rng.random() * 1.6, .6 + .3 * K.rng.random(), K.rng.choice(["#3f5a30", "#4d6b38", "#5b7a40"]))
    wl = ST("#8f7a50")
    a, c, d, e = (-1003.4, 753.4), (-1005.9, 752.8), (-1007.8, 752.35), (-1015.0, 750.8)     # the gate where the map's steps go up
    FRONTS.append((a, e))
    for p, q in ((a, c), (d, e)):
        rail_run([p, q], 0, wall=wl, wh=1.15, gap=0, ww=.24)
        y0 = ground(*p)
        f = Frame(p, q, (-1008, 760), y0)
        n = int(f.W / .9)
        for j in range(n + 1):
            f.box("#8a6f52", f.W * j / n - .05, f.W * j / n + .05, 1.2, 1.95, .03, .03, "FKLRT")
        for z in (1.4, 1.75):
            f.box("#8a6f52", 0, f.W, z, z + .1, .05, 0, "FKT")
    g = Frame(c, d, (-1008, 760), ground(*c))
    for j in range(13):
        x = g.W * j / 12
        g.box(IRON, x - .012, x + .012, .05, 2.5 + .25 * math.sin(math.pi * j / 12), .012, .012, "FKLR")
    for z in (.2, 1.2, 2.35):
        g.box(IRON, 0, g.W, z, z + .05, .02, .02, "FKTB")
    if not K.FAR:
        SOLID.append(["wall", c, d, ground(*c) - .5, ground(*c) + 2.5])
        for s in range(6):
            q = g.game(g.W / 2, 1.2 + s * .4, 0)
            top = max(.1 + s * .17, max(surf(q[0], q[2], .6), terr(q[0], q[2])) - g.y0 + .08)
            g.box("#a39d8e", 0, g.W, -.5, top, -(1.0 + s * .4), 1.4 + s * .4, "FKLRT")


def pigeon():
    """the tavern with its tall bay on the mapped front, and the white two-storey house beside it (not on the map)"""
    rn, wt = RN("#ebeae4"), PT("#ecebe5")
    H = 9.6
    b = B(174, H, rn, D=10, rear=6.0, fe=[(-979.2, 755.6), (-972.7, 756.3)])
    f = b.F
    s = f.W
    facade(f, rn, H, [], zb=3.3)
    bay(f, s / 2, s * .6, .7, [(4.5, 1.75), (7.2, 1.55)], "#ecebe5", 3.95, 9.1, .6, nx=1)
    gable(f, s * .16, s * .84, H, 1.7, "ped", rn, "#d6d2c6", ball=False)
    coping(f, 0, s, H)
    k = "#1c1d1f"
    shop(f, 3.8, k, "#222426", [("w", 1.3), ("d", 1.1), ("w", 1.3)], "TAVERN", "#d5d3cb", trim="#26282b", wall=rn, lights=1, mull=1, riser=.4, fh=.65)
    f.chimney(BR("#96583f"), s - .4, 5, 9.4, 11.3, .8, 1.2, 4)
    b.done("tavern with the tall bay")
    n0 = K.tris()
    g = lambda x, yy: tuple(f.game(x, yy, 0)[k_] for k_ in (0, 2))
    q = [g(s, .15), g(s + 5.4, .15), g(s + 5.4, 8.6), g(s, 8.6)]
    F = Frame(q[0], q[1], g(s + 2.5, 5), b.y0)
    FRONTS.append((q[0], q[1]))
    K.body(wt, q, b.y0 - 2.6, b.y0 + 7.2, skip=[(q[0], q[1])])
    K.roof(SL("#565a62"), wt, q, b.y0 + 7.2, 1.7, "hip", over=.2)
    if not K.FAR:
        SOLID.append(["ring", q, b.y0 - 2, b.y0 + 7.2])
    W = F.W
    facade(F, wt, 7.2, [R(4.75, 1.45, xs=[.3, .72], w=.9, arch="seg", rise=.18, nx=0, col="#2a2c2e")], zb=3.6)
    facade(F, rn, 3.6, [R(.9, 2.0, xs=[.5, .82], w=1.15, nx=0, nz=0, col="#54585a", lit=True), R(.1, 2.25, xs=[.16], w=.9, kind="door", dcol="#565b60")], bands=[(z, .03, "#b9b8b2") for z in (.7, 1.2, 1.7, 2.2, 2.7)])
    F.box("#3b3e42", 0, W, 3.5, 3.8, .16, always=True)
    F.box("#3b3e42", 0, W, 7.05, 7.25, .22, .2, "FKLRTB", always=True)
    F.chimney(BR("#96583f"), W * .3, 5, 8, 9.9, .8, 1.2, 4)
    if not K.FAR:
        K.COUNT.append(["white two-storey house (not mapped)", K.tris() - n0])

ORIEL = "#e9e6dc"


def unit_c(F, x0, x1, H, red, cr, dwelling, gab, text=""):
    W = x1 - x0
    xm = (x0 + x1) / 2
    two = [cr, "#a24f38"]
    dk = "#b06048"
    if dwelling:
        rows = [R(.85, 1.55, xs=[.62], w=2.3, arch="seg", rise=.75, nx=2, nz=1, stripe=two, sw=.42), R(.15, 2.0, xs=[.17], w=.85, arch="round", kind="door", dcol="#1b1c1e", stripe=two, sw=.34)]
        rows[1]["xs"] = [.85]
        rows[0]["xs"] = [.38]
    else:
        rows = [R(.5, 1.75, xs=[.33], w=2.2, arch="seg", rise=.7, nx=1, nz=0, stripe=two, sw=.42, lit=True), R(.1, 2.1, xs=[.8], w=1.0, arch="round", kind="door", dcol="#2a2c2e", glazed=.6, stripe=two, sw=.34)]
    rows += [R(7.3, 1.4, xs=[.32, .68], w=.95, arch="round", nx=0, stripe=two, sw=.22)]
    facade(F, red, H, rows, x0, x1, bands=[(.55, .16, cr), (1.05, .16, cr), (1.55, .16, cr), (2.05, .16, cr), (3.75, .22, cr, .1), (6.75, .14, cr), (8.0, .1, cr), (H - .3, .16, dk, .08)])
    bay(F, xm, 2.6, .55, [(4.45, 1.55)], ORIEL, 4.15, 6.3, .5, "#5b5e64", nx=0)
    vous(F, Op(xm, 2.7, 6.0, .35, "seg", .55), .3, two, .03, 13)
    if gab:
        gable(F, x0 + W * .24, x1 - W * .24, H, 1.6, gab, red, cr, ball=False)
    for x in (x0, x1):
        F.box(red, x - .16, x + .16, -.5, H + .5, .14, .2, "FLRT", always=True)
    F.box(cr, x0, x1, H - .02, H + .12, .14, .25, "FKLRT", always=True)
    if text:
        F.box("#cf5a30", x0 + W * .33 - .9, x0 + W * .33 + .9, 2.05, 2.42, -.02)
        F.text(text, x0 + W * .33, 2.22, .06, .2, "#f2d9a0", 1.6)


def striped_c():
    red, cr = BR("#96583f"), "#dfd3b8"
    b = B(173, 9.8, red, D=10, rear=6.5)
    unit_c(b.F, 0, b.F.W, 9.8, red, cr, True, "step")
    b.done("striped arches, dwelling")
    H = 9.8
    b = B(171, H, red, D=10, rear=6.8, cuts=(.21, .47, .627, .81))
    fr = b.fr                                     # seen from the street: left = east
    st, dr = ST("#b3924f"), "#e6e1d3"
    k = "#1d1e20"
    for F, n1, gab, tx in ((fr[0], 2, None, "ART ROOM"), (fr[1], 3, "step", "GALLERY"), (fr[2], 2, None, "")):
        W = F.W
        facade(F, st, H, [R(4.3, 1.75, n1, .95, nx=0, head="key", hcol="#b0603f"), R(7.3, 1.35, 2, .95, nx=0, head="key", hcol="#b0603f")], zb=3.4, bands=[(4.0, .12, BR("#a5533b")), (6.7, .22, BR("#a5533b")), (9.2, .14, BR("#a5533b"), .05)])
        parts = [("w", 1)] if n1 == 2 and tx else ([("w", 2.6), ("d", .8)] if tx else [("d", .9), ("w", 2.2)])
        shop(F, 3.7, k, "#e9e8e2" if tx else "#24262a", parts, tx, "#6f8b9a", trim="#e4e2da" if tx else k, wall=st, mull=4 if tx else 0, lights=0, riser=.35, dcol="#e4e2da" if tx else "#1f4a34")
        for x in (.12, W - .12):                  # black pilasters with heavy carved heads
            F.box(k, x - .17, x + .17, -.5, 3.0, .2)
            F.box(k, x - .22, x + .22, 3.0, 3.75, .42)
            F.box(k, x - .16, x + .16, 3.75, 4.0, .3)
            F.blob(k, x, -.3, 3.95, .2)
        if gab:
            gable(F, W * .24, W * .76, H, 1.7, gab, st, "#b0603f", wins=[], ball=False)
        coping(F, 0, W, H, "#a5533b")
        F.pipe(.05, 3.8, H - .4)
        F.chimney(st, .1, 5, H, H + 1.9, .7, 1.3, 4)
    for j, F in enumerate(fr[3:]):
        unit_c(F, 0, F.W, H, red, cr, False, "step", "CORNER STORE" if j == 0 else "")
    b.done("three stock and two striped fronts")


def sombrero():
    st, red = ST("#bb9a58"), "#b0603f"
    H = 7.2
    b = B(175, H, st, D=10, rear=6.0, roof=("x", 2.6, SL("#565a62")), fe=[(-941.5, 759.7), (-939, 760), (-937.8, 760.1), (-927.6, 761.2), (-926.3, 762.8)], cuts=(.13,))
    F = b.fr[1]
    e = b.fr[0]
    e.rect(st, 0, e.W, -.6, H)
    W = F.W
    facade(F, st, H, [R(4.35, 1.45, 5, 1.15, arch="seg", rise=.4, nx=0, stripe=[red, "#a5552f"], sw=.3)], zb=3.4, bands=[(3.95, .14, red, .04), (6.7, .3, red, .06)])
    F.dentils(red, 0, W, 6.98, .14, .16, .14, .32)
    s = W * .72
    shop(F, 3.75, "#2c4c9c", "#2f55ab", [("w", 5.0), ("d", .9)], "CANTINA HOUSE", "#f0ead2", x0=0, x1=s, trim="#e6e4dc", dcol="#27468f", wall=st, mull=5, riser=.5, fh=.6)
    wt = PT("#eceae4")
    facade(F, wt, 3.75, [R(.95, 1.35, xs=[.5], w=1.9, arch="seg", rise=.5, nx=2, nz=1, head="sur", hcol="#d9d5c8", lit=True)], x0=s, x1=W)
    for x in (.27, .74):
        gdormer(F, W * x, 1.2, H + 1.0, 1.35, 1.5, "#565b64", SL("#4a4e56"), .75, frame="#ecebe4")
    f = flank(b, "L", st, rows=[R(4.35, 1.45, 3, 1.1, arch="seg", rise=.35, nx=0)]) if False else None
    F.chimney(st, 0.5, 5, H + 1.2, H + 4.2, .8, 1.3, 4)
    b.done("five-arched stock front, blue shop")


def chapel():
    fl, st, tl = ("s2_flint", "#6b6862"), "#c9bd9c", TL("#6e5646")
    y = ground(-900.5, 764.8)
    b = B(79, 5.6, fl, D=40, y0=y, low=1.5)
    F = b.F                                       # north wall, 18.8 m; left = east
    W = F.W
    ops = facade(F, fl, 5.6, [R(1.9, 1.9, xs=[.30, .395, .49, .60, .69, .785], w=.52, arch="round", nx=0, nz=0, col="#8f8a7a", sill=st, head="sur", hcol=st, lit=False), R(2.6, .9, xs=[.08, .15], w=.4, arch="round", nx=0, nz=0, col="#8f8a7a", sill=st, head="sur", hcol=st)])
    for x in (.0, .205, .545, 1.0):
        F.box(st, W * x - .28, W * x + .28, -1, 4.2, .4, 0, "FLRT", always=True)
        F.f(st, [(W * x - .28, -.4, 4.2), (W * x + .28, -.4, 4.2), (W * x + .28, 0, 4.9), (W * x - .28, 0, 4.9)])
    F.box(st, 0, W, 1.55, 1.7, .05)
    F.pipe(W * .235, .2, 5.3)
    F.pipe(W * .46, .2, 5.3)
    g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
    K.roof(tl, fl, [g(W * .2, 0), g(W, 0), g(W, 9.6), g(W * .2, 9.6)], y + 5.6, 3.0, "x", over=.35)
    K.roof(tl, fl, [g(0, 0), g(W * .2, 0), g(W * .2, 8.6), g(0, 8.6)], y + 5.0, 2.4, "x", over=.3)
    F.cyl("#8f989a", W * .72, 4.8, 8.4, 11.6, .28, 0.02, 6, always=True)
    b.done("old flint chapel")
    n0 = K.tris()
    pts = [(-912.4, 762.0), (-906, 762.9), (-899, 763.9), (-892.2, 764.9)]
    pts = [(x, z - 1.2) for x, z in pts]
    rail_run(pts, 0, wall=("s2_rag", "#a39a86"), wh=1.05, gap=0, ww=.4)
    for x, z, w, h in ((-908.7, 760.2, 1.5, 1.25), (-906.6, 760.5, 1.3, 1.15), (-910.6, 759.9, .9, .95)):
        f = Frame((x - w / 2, z), (x + w / 2, z + .1), (x, z + 1), ground(x, z))
        f.box("#5d6b5f", 0, w, -.2, h, 0, .5, "FKLRT", always=True)
        f.box("#4f5c52", w / 2 - .02, w / 2 + .02, .05, h - .1, .012)
    if not K.FAR:
        K.COUNT.append(["chapel's rubble wall and cabinets", K.tris() - n0])


def orchid():
    wt, li = "#e9e7e0", "#c79bc4"
    b = B(161, 5.4, RN("#e6e4dc"), D=11, rear=4.6, roof=("y", 2.6, SL("#5a5d63"), .1))
    F = b.F
    W = F.W
    big = [R(3.5, .95, xs=[.18, .5, .82], w=min(W * .29, 1.95), arch="round", nx=1, nz=1, col=wt, sill=None, lit=True)]
    facade(F, wt, 5.4 + .1, big, zb=3.2, t=.1)
    F.f(wt, [(0, 0, 5.5), (W, 0, 5.5), (W / 2, 0, 8.0)])
    if not K.FAR:
        for j in range(9):                         # pierced tracery in the gable
            x = W * (.2 + .6 * j / 8)
            h = 2.35 * (1 - abs(x - W / 2) / (W / 2))
            F.beam("#bfbdb4", (x, -.05, 5.6), (x, -.05, 5.6 + h * .85), .05, .05)
        for s in (.3, .5, .7):
            F.disc("#cfcdc4", W * s, 5.95 + (.7 if s == .5 else 0), .28, .28, .07, 10)
            F.disc("#a9a8a2", W * s, 5.95 + (.7 if s == .5 else 0), .15, .15, .08, 8)
        for a in (-.1, W + .1):
            p, q = (a, -.25, 5.35), (W / 2, -.25, 8.1)
            F.beam(wt, p, q, .28, .08)
            for j in range(1, 9):
                x, z = p[0] + (q[0] - p[0]) * j / 9, p[2] + (q[2] - p[2]) * j / 9
                F.blob(wt, x, -.27, z - .22, .11)
        F.cyl(wt, W / 2, -.2, 7.9, 8.8, .07, .03, 6)
    shop(F, 3.4, li, "#d9b6d6", [("d", .9), ("d", .9), ("w", 3.0)], "LILAC KITCHEN", "#7d2f7a", trim=wt, dcol=li, wall=RN("#e6e4dc"), riser=.6, mull=2, lights=1)
    if not K.FAR:                                    # the lilac arches over both doors and the glass
        w = W - .12
        for x, a in ((.06 + w * .094, .75), (.06 + w * .281, .75), (.06 + w * .53, 1.3), (.06 + w * .84, 1.3)):
            vous(F, Op(x, a, .6, 1.6, "seg", .45), .15, [li], .05, 9)
    b.done("white timber-and-glass front")


def lime():
    st, red = ST("#b9984e"), BR("#ad5a3c")
    H = 10.4
    b = B(162, H, st, D=10, rear=8.0)
    F = b.F
    W = F.W
    facade(F, st, H, [R(4.3, 1.75, xs=[.5], w=2.4, arch="seg", rise=.42, nx=0, mull=(.25, .75), stripe=["#ad5a3c", "#b96a48"], sw=.36), R(8.0, 1.3, xs=[.33, .67], w=1.0, nx=0)],
           zb=3.4, bands=[(7.0, .35, red), (7.75, .1, "#a5533b", .04), (9.7, .3, red, .05)])
    for x in (0.0, W - .45):
        F.rect(red, x, x + .45, 3.4, H, -.015)
    lm = "#a4cf3a"
    shop(F, 3.75, lm, "#a9d23f", [("d", .8), ("w", 1.6), ("d", 1.1), ("w", 1.6)], "ISLAND KITCHEN", "#24452a", trim=lm, dcol="#5a4334", wall=st, lights=0, mull=0, riser=.45, fh=.65)
    if not K.FAR:
        for x in (.36, .83):
            vous(F, Op(W * x, 1.35, .6, 1.75, "seg", .5), .16, [lm], .05, 9)
    corn(F, 0, W, H, "#a5533b", .28)
    F.chimney(red, W * .3, 5, H, H + 1.6, .7, 1.2, 3)
    b.done("lime green arched shop")


def grey_pair_and_gable():
    gr = RN("#c9cbcc")
    def fin(F, b):
        for x in (0.0, F.W):
            F.cyl("#9a9c9c", min(max(x, .15), F.W - .15), .15, 11.9, 12.4, .12, .05, 6)
    plain(164, 11.9, gr, 3.7, "#8a5236", "#8f5a3c", [("w", 1.6), ("d", 1.0)], "FLOWER BAR", "timber-slat shop", ink="#3a2a22", n=1, w=1.1, z1=4.9, z2=8.3, h1=1.7, h2=1.45, nx=1, finish=fin, rear=6.5, mull=1)
    plain(165, 11.9, gr, 3.7, "#1f8a4c", "#218f50", [("w", 2.8), ("d", .8)], "HAIR FASHIONS", "green shop", ink="#f0f2ea", n=1, w=1.1, z1=4.9, z2=8.3, h1=1.7, h2=1.45, nx=1, finish=fin, rear=8.0, lights=0)
    cr = ("s2_rough", "#d8d0bc")
    H = 5.9
    b = B(166, H, cr, D=10, rear=5.5, roof=("y", 4.3, TL("#7a5846"), .12))
    F = b.F
    W = F.W
    facade(F, cr, H, [R(4.0, 1.5, xs=[.2, .5, .8], w=1.15, nx=2, nz=0, col="#8f8375"), R(.95, 1.75, xs=[.5], w=2.7, nx=1, nz=0, col="#eceae2", lit=True), R(.1, 2.15, xs=[.13, .87], w=.9, kind="door", dcol="#1d1e20")], bands=[(3.35, .22, "#c9c0aa", .06)])
    pwin(F, W * .42, H + 1.0, 1.0, 1.3, "#8f8375", nx=1, nz=1)
    pwin(F, W * .58, H + 1.0, 1.0, 1.3, "#8f8375", nx=1, nz=1)
    if not K.FAR:
        F.beam("#3a3c3e", (W * .3, -.05, H + 1.2), (W * .3, -1.3, H + 1.2), .05)
        F.beam("#3a3c3e", (W * .3, -.05, H + .5), (W * .3, -1.0, H + 1.15), .04)
    b.done("cream roughcast gable")


def s_167_168():
    wt = RN("#e9e8e3")
    H = 11.0
    b = B(167, H, wt, D=9, rear=7.0)
    F = b.F
    W = F.W
    facade(F, wt, H, [R(4.4, 2.2, xs=[.5], w=3.2, nx=2, nz=0, col="#dfe2e2"), R(8.1, 1.5, xs=[.28, .72], w=1.05, nx=0)], zb=3.3)
    shop(F, 3.7, "#e9e8e3", "#a8cfdd", [("d", .9), ("w", 2.6)], "PRINT SHOP", "#2f5f7a", trim="#eceae4", wall=wt, lights=0, mull=1, riser=.4)
    F.box("#d9649c", 1.2, W - .1, 0, .4, .1)
    coping(F, 0, W, H)
    b.done("white render, picture window")
    br, hd = BR("#7d4a3c"), "#b5603a"
    H = 10.7
    b = B(168, H, br, D=11, rear=6.5, cuts=(.33, .68), roof=("x", 2.7, TL("#54453d")))
    for j, F in enumerate(b.fr):
        W = F.W
        fr = "#4a3029"
        facade(F, br, H, [R(4.6, 1.7, 2, 1.3, nx=1, nz=0, col=fr, head="lin", hcol=hd, sill=hd) if j != 1 else R(4.6, 1.7, xs=[.5], w=2.7, nx=2, nz=0, col=fr, head="lin", hcol=hd, sill=hd),
                          R(7.9, 1.6, 2, 1.3, nx=1, nz=0, col=fr, head="lin", hcol=hd, sill=hd) if j != 1 else R(7.9, 1.6, xs=[.5], w=2.7, nx=2, nz=0, col=fr, head="lin", hcol=hd, sill=hd)], zb=3.4, bands=[(7.0, .12, "#633a2f"), (10.2, .14, "#633a2f", .05)])
        shop(F, 3.0, "#6a2f26", "#6a2f26" if j != 2 else "#4fa3d8", [("w", 2.6), ("d", .9)] if j == 2 else [("d", .9), ("w", 2.6)], "GLASS & GLAZING" if j == 2 else ("ADVICE CENTRE" if j == 0 else ""), "#f0eee6", trim="#6a2f26", wall=br, lights=0, mull=1, riser=.35, fh=.4)
        for x in (0.0, W - .42):                                  # brick piers, and a sloping hood over the opening between
            F.box(br, x, x + .42, -.6, 3.75, .2, 0, "FLRT", always=True)
        F.f(hd, [(.5, -.45, 2.95), (W - .5, -.45, 2.95), (W - .5, 0, 3.75), (.5, 0, 3.75)])
        for x, s in ((.5, 1), (W - .5, -1)):
            F.f(hd, [(x, -.45, 2.95), (x, 0, 3.75), (x, 0, 2.95)][::s])
        F.box(hd, .5, W - .5, 2.85, 2.97, .45, always=True)
        F.pipe(0.0, .1, H - .2)
        if j == 1:
            a, c = W * .06, W * .94
            F.f(("rc_glass", "#ffb060"), [(a, -.02, H), (c, -.02, H), (W / 2, -.02, H + 2.3)])
            F.f(br, [(a - .6, 0, H - .05), (c + .6, 0, H - .05), (W / 2, 0, H + 2.75)])
            g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
            K.roof(TL("#54453d"), None, [g(-.35, -.1), g(W + .35, -.1), g(W + .35, 5), g(-.35, 5)], b.y0 + H - .05, 2.95, "y", over=.2)
            if not K.FAR:
                for x in (.35, .5, .65):
                    h = 2.3 * (1 - abs(x - .5) / .44)
                    F.beam(fr, (W * x, -.05, H), (W * x, -.05, H + h), .08, .04)
                F.beam(fr, (W * .28, -.05, H + 1.05), (W * .72, -.05, H + 1.05), .08, .04)
                for x0 in (a, c):
                    F.beam(fr, (x0, -.05, H), (W / 2, -.05, H + 2.3), .14, .05)
    b.done("1980s red-brown block")


def sooty_twins():
    st = "#cfc4a6"
    for i, wall, c, fas, parts, tx, kw in ((169, ST("#837a68"), "#4c3f7a", "#4b3a86", [("w", 1.2), ("w", 3.2)], "NIGHT ROOM", {"goods": ["#8f86c4", "#d8d6e2"]}),
                                           (170, ST("#a49a80"), "#96306f", "#8f2f6b", [("w", 1.6), ("d", 1.0), ("w", 1.6)], "HOT FOOD", {"dcol": "#96306f", "x0": .95})):
        H = 11.6
        b = B(i, H, wall, D=10, rear=6.5)
        F = b.F
        W = F.W
        facade(F, wall, H, [R(4.6, 1.9, 2, 1.0, nx=0, head="cped" if i == 170 else "ped", hcol=st, sill=st), R(8.35, 1.5, 2, 1.0, nx=0, head="sur", hcol=st, sill=st)], zb=3.4, bands=[(4.15, .16, st, .08), (7.55, .2, st, .1)])
        shop(F, 3.8, c, fas, parts, tx, "#e6dfe8" if i == 169 else "#e4c46a", trim=c, wall=wall, lights=0, mull=1, riser=.5, fh=.65, **kw)
        corn(F, 0, W, H, st, .4, True)
        if not K.FAR:
            for j in range(12):
                F.blob(K.rng.choice(["#5b7a40", "#6d7a3a", "#4d6b38"]), W * K.rng.random(), -.2, K.rng.choice([H + .1, 7.8, 4.35]), .1 + .1 * K.rng.random())
        if i == 169:
            F.box("#8f9294", .25, W * .3, .05, 2.6, .1, faces="FLR")
        else:                                         # the black strip with the blue door of the rooms above
            facade(F, "#1e1f22", 3.8, [R(.06, 2.35, xs=[.5], w=.72, kind="door", dcol="#2f5fa8", light=.35)], 0, .95, y=-.06)
        b.done("sooty stock twin, stone hoods")


def s_151_155():
    red, wt = BR("#a9553a"), RN("#e9e7df")
    H = 9.6
    b = B(151, H, red, D=10, rear=7.2, roof=("y", 3.6, TL("#8a4c36"), .12))
    F = b.F
    W = F.W
    st = "#e2dac8"
    facade(F, red, H, [R(5.0, 1.7, xs=[.2, .5, .8], w=.95, nx=0, head="key", hcol="#c4785a", sill=st), R(8.0, 1.2, xs=[.22, .5, .78], w=.85, nx=0, head="lin", hcol=st, sill=st)], zb=4.1, bands=[(4.65, .12, st, .06), (7.3, .26, "#8d4430", .06)])
    pwin(F, W / 2, H + 1.0, .8, 1.1, nx=0, head=st)
    facade(F, wt, 4.1, [R(1.5, 1.6, xs=[.34], w=1.1, nx=0), R(.45, 2.15, xs=[.8], w=.95, kind="door", dcol="#1d1e20", light=.35, head="ped", hcol="#efede6"), R(.05, .5, xs=[.34], w=1.2, nx=0, nz=0)])
    F.box("#d9d5c8", 0, W, 4.05, 4.3, .15, always=True)
    b.done("red brick gable over white ground storey")
    red2 = BR("#a4543f")
    plain(152, 9.4, red2, 3.7, "#b8495a", "#c4566a", [("d", .9), ("w", 2.4)], "SECURITY SERVICES", "plain modern red brick", ink="#f0e4e4", dcol="#8d8f90", n=1, xs=[.36], w=2.0, z1=5.0, z2=7.6, h1=1.4, h2=1.1, nx=2, nz=0, wcol="#3a2f2c", lights=0, mull=1, rear=7.0,
          finish=lambda F, b: F.rect("#b04556", F.W * .34, F.W - .3, .1, 2.8, -.08))
    H = 11.2
    bh = "#5a4236"
    plain(153, H, PT("#e9e6de"), 3.8, "#33373a", "#23272a", [("w", 1.8), ("d", 1.0), ("w", 1.8)], "NOODLE HOUSE", "white brick, dark brown hoods", ink="#d8a83a", size=.4, z1=4.9, z2=8.2, h1=1.8, h2=1.45, w=1.1, head_="cped", hcol=bh, sill=bh, nx=0,
          rear=9.0, lights=0, cornice="#5a4236")
    bl = "#28509c"
    plain(154, 11.4, PT("#e6e6e2"), 3.8, "#2450a4", "#2a5cb8", [("w", 2.6), ("d", 1.0)], "FOOD & WINE", "white brick, blue shop", ink="#f2f4f6", size=.45, n=1, w=1.25, z1=4.9, z2=8.4, h1=1.9, h2=1.5, head_="ped", hcol=bl, sill=bl, nx=0, rear=7.5,
          lights=0, mull=3, goods=["#d8483a", "#e8c24a", "#4a8a4e", "#e6e2d8", "#d07a30"], cornice=bl, fh=.8)
    red_corner()


def s_156_158():
    wt = PT("#eae8e1")
    H = 11.2
    b = B(156, H, wt, D=13, rear=9.0, cuts=(.42, .85), fe=[(-780.4, 748.7), (-785.2, 749.8), (-790.2, 750.9), (-791.4, 752.3)])
    for j, F in enumerate(b.fr):
        W = F.W
        if W < 2.5:
            facade(F, wt, H, [])
            F.box("#d99a2c", 0, W, 2.95, 3.6, .15, always=True)
            continue
        facade(F, wt, H, [R(4.9, 1.8, 2, 1.1, nx=0, head="hood", hcol="#dcd8cc"), R(8.4, 1.5, 2, 1.1, nx=0, head="lin", hcol="#dcd8cc")], zb=3.3)
        shop(F, 3.65, "#8a2f2a", "#e0a030", [("w", 2.0), ("d", 1.0)] if j == 0 else [("w", 1), ("w", 1)], "CONVENIENCE STORE" if j == 0 else "", "#7a2a22", trim="#93352f", wall=wt, lights=0, fh=.65)
        corn(F, 0, W, H, "#d6d2c5", .3, True)
    f = flank(b, "R", wt, rows=[R(4.9, 1.6, 3, 1.1, arch="seg", rise=.2, nx=0, head="hood", hcol="#dcd8cc"), R(8.4, 1.5, 3, 1.1, nx=0, head="lin", hcol="#dcd8cc")])
    corn(f, 0, f.W, H, "#d6d2c5", .42, True)
    f.box("#e0a030", 0, f.W * .7, 2.95, 3.6, .15)
    f.box("#b9ab93", 0, f.W, -.8, 1.0, .16)
    for x in (.12, .3, .48):
        f.rect("#7f2f3a", f.W * x - .8, f.W * x + .8, 1.2, 2.8, -.16)
    b.done("white corner, yellow-orange fascia")
    pk, st = RN("#e9ddd6"), "#efe8df"
    H = 11.3
    b = B(157, H, pk, D=9.5, rear=8.5, cuts=(.42,))
    e, w_ = b.fr
    fw = [(e, 1), (w_, 2)]
    F = b.F
    W = F.W
    facade(F, pk, H, [R(4.9, 1.9, xs=[.5], w=1.15, arch="seg", rise=.18, nx=0, head="cped", hcol=st, col="#6d8fae"), R(4.9, 1.9, xs=[.17, .83], w=1.1, arch="seg", rise=.18, nx=0, head="hood", hcol=st, col="#6d8fae"), R(8.6, 1.5, xs=[.17, .5, .83], w=1.05, nx=0, head="lin", hcol=st)], zb=3.4)
    e.rect(pk, 0, e.W, 3.3, 3.5, .1)
    shop(e, 3.7, "#3c4245", "#454b4e", [("w", 1.6), ("d", .8)], "", trim="#4a5154", wall=pk)
    shop(w_, 3.7, "#2b6aa6", "#2f73b2", [("d", .8), ("w", 2.4)], "BLUE ANCHOR CAFE", "#f0ecdc", trim="#3a78b0", wall=pk, mull=2)
    corn(F, 0, W, H, "#4a4c4e", .25)
    for x in (.05, .5, .95):
        F.chimney(RN("#cfc7b8"), W * x, 5, H, H + 1.5, .7, 1.2, 3)
    b.done("pale pink-white, curved pediment")
    H = 11.2
    b = B(158, H, wt, D=14, rear=9.5, fe=[(-760.3, 745.3), (-761.7, 744.3), (-768.7, 745.9), (-773.3, 747)], cuts=(.13, .68))
    c, m, w_ = b.fr
    st = "#e6e2d6"
    facade(c, wt, H, [])
    for F, big in ((m, True), (w_, False)):
        W = F.W
        if big:
            facade(F, wt, H, [R(4.8, 1.9, xs=[.27], w=2.3, arch="seg", rise=.2, nx=0, mull=(.25, .75), head="cped", hcol=st), R(4.8, 1.9, xs=[.8], w=1.0, arch="seg", rise=.18, nx=0, head="hood", hcol=st),
                              R(8.5, 1.4, xs=[.27], w=2.3, nx=0, mull=(.25, .75), head="lin", hcol=st), R(8.5, 1.4, xs=[.8], w=1.0, nx=0, head="lin", hcol=st)], zb=3.4)
        else:
            facade(F, wt, H, [R(4.8, 1.9, xs=[.5], w=2.3, arch="seg", rise=.2, nx=0, mull=(.25, .75), head="cped", hcol=st), R(8.5, 1.4, xs=[.5], w=2.3, nx=0, mull=(.25, .75), head="lin", hcol=st)], zb=3.4)
    k = "#222326"
    shop(m, 3.9, k, k, [("d", .9), ("w", 3.0), ("d", 1.0)], "PUZZLE ROOMS", "#c0483a", trim="#2a2b2e", wall=wt, lights=0, riser=.8, size=.4)
    shop(c, 3.9, k, k, [("w", 1.0)], "", trim="#2a2b2e", wall=wt, lights=0, riser=.8)
    shop(w_, 3.7, "#e9e6dd", "#e2ddd0", [("d", .9), ("w", 2.4)], "GIFT ROOM", "#55585a", trim="#efece4", wall=wt, lights=1, mull=2, riser=.75)
    if not K.FAR:
        for x in (.15, .85):
            for j in range(7):
                w_.blob(K.rng.choice(["#4d6b38", "#5f7d42", "#c06a8a"]), w_.W * x + K.rng.uniform(-.2, .2), -.45, 2.9 + K.rng.uniform(-.2, .2), .14)
    f = flank(b, "L", wt, rows=[R(4.9, 1.8, 3, 1.0, nx=0, head="lin", hcol=st), R(8.5, 1.4, 3, 1.0, nx=0, head="lin", hcol=st)])
    f.box(k, 0, f.W * .5, -.8, 3.7, .18)
    for F in b.fr:
        corn(F, 0, F.W, H, "#5a5c5e", .25)
    m.chimney(RN("#cfc7b8"), m.W, 5, H, H + 1.5, .7, 1.2, 4)
    b.done("white corner, black shop")


def south_row_1():
    # dark red corner by the steep side road
    red = BR("#7f4636")
    b = plain(86, 9.5, red, 3.45, "#e9e7e0", "#a9c6d6", [("w", 2.2), ("d", 1.0), ("w", 1.6)], "DRESSMAKER", "dark red corner", ink="#2b4a6a", head_="lin", hcol="#e2ddd0", sill="#e2ddd0", z1=4.4, z2=7.1, h2=1.3, w=1.1, nx=0, rear=9.4, D=11, lights=0)
    f = flank(b, "R", red, rows=[R(4.6, 1.3, xs=[.75], w=.8), R(7.0, 1.2, xs=[.75], w=.8)])
    f.rect(RN("#d9ccb0"), 0, f.W, -1.0, 2.7, -.15)
    plain(150, 10.0, BR("#b35a3a"), 3.55, "#eceae4", "#cfd8dc", [("w", 2.6), ("d", 1.0)], "SEASIDE GRILL", "orange-red newer brick", ink="#26282a", z1=4.6, z2=7.4, w=1.0, nx=0, rear=6.0, lights=0, mull=1)
    w = PT("#e9e8e2")
    plain(149, 10.0, w, 3.55, "#e07a28", "#26241f", [("d", .8), ("w", 2.6), ("d", .8)], "SUPPER ROOM", "plain white twin, orange shop", ink="#c9a24a", dcol="#3a302a", z1=4.6, z2=7.4, w=1.05, nx=0, rear=6.0, mull=3, goods=["#d8a060", "#8a5a3a"])
    plain(148, 10.0, w, 3.5, "#c3c8ca", "#e9e9e5", [("w", 2.6), ("d", .9)], "", "plain white twin, pale grey shop", dcol="#4a3429", z1=4.6, z2=7.4, w=1.05, nx=0, rear=6.0, mull=3)


def stucco(F, H, top, col):
    for z in [top + .35 + j * .42 for j in range(int((H - top - .9) / .42))]:
        for x in (0.0, F.W - .5):
            F.box(col, x, x + .5, z, z + .37, .05, faces="FLRT")


def south_row_2():
    ow, wt = RN("#ece7da"), RN("#efede7")
    for i, wall, H, c, fas, tx, ink in ((147, ow, 10.2, "#1f2123", "#212325", "CURTAINS & FABRICS", "#d8d6cf"), (146, wt, 10.2, "#eceae4", "#26345e", "DRESS AGENCY", "#e6e6ea")):
        plain(i, H, wall, 3.6, c, fas, [("w", 1.7), ("d", .9), ("w", 1.7)], tx, "stucco, bracketed cornice", ink=ink, z1=4.7, z2=7.5, h2=1.3, w=1.0, nx=0, head_="hood", hcol="#e2dccb", cornice="#e6e0d0", rear=7.5,
              finish=lambda F, b, w=wall: stucco(F, b.H, 3.6, "#e4decf"), lights=1 if i == 147 else 0)
    def d145(F, b):
        F.box("#3c4046", F.W * .5 - .7, F.W * .5 + .7, 10.4, 11.4, -1.0, 2.4, "FLRT")
    plain(145, 10.4, ST("#957644"), 3.6, "#e2dfd6", "#cfd6da", [("d", .9), ("w", 2.7)], "NOTARY & WILLS", "brown-yellow stock", ink="#4a5a6a", z1=4.6, z2=7.5, h1=1.85, h2=1.6, w=1.2, nx=1, nz=1, wcol="#2c3a4c", dcol="#6a4a34", rear=8.0, finish=d145, lights=0)
    cy, st = RN("#d9bd90"), "#e9e2cf"
    def f144(F, b):
        F.quoins(st, 0, 3.9, 10.4, 1)
        F.quoins(st, F.W, 3.9, 10.4, -1)
        F.box(st, 0, F.W, 7.1, 7.35, .14)
        F.chimney(BR("#8b4b35"), .1, 4, 11, 13, .7, 1.3, 4)
    plain(144, 11.0, cy, 3.75, "#33383d", "#3d4247", [("w", 1.8), ("d", 1.0), ("w", 1.8)], "ESTATE AGENTS", "cream-yellow, stone quoins", ink="#c9cdd0", z1=4.75, z2=7.8, h1=1.8, h2=1.55, w=1.05, nx=1, nz=3, head_="hood", hcol=st, sill=st, cornice=st, rear=8.0, finish=f144, lights=0, mull=0)
    def f143(F, b):
        if not K.FAR:
            F.cyl("#9aa0a4", F.W * .4, 2, 9.4, 11.6, .03, n=4)
            for j in range(6):
                F.beam("#9aa0a4", (F.W * .4 - .8 + .1 * j, 2, 11.0 + .08 * j), (F.W * .4 + .2 + .1 * j, 2, 11.0 + .08 * j), .02)
    plain(143, 9.4, PT("#ecebe6"), 3.5, "#c22b30", "#cf3136", [("w", 1.4), ("d", 1.0), ("d", .7)], "CURRY LOUNGE", "plain white, red shop", ink="#2a4a9a", dcol="#c22b30", z1=4.4, z2=7.0, h1=1.6, h2=1.3, w=1.0, nx=2, nz=3, rear=6.0, finish=f143, lights=0, size=.4, fh=.65)
    gy, tim = PT("#71767a"), "#8a4f2c"
    plain(142, 9.4, gy, 3.5, tim, "#26221f", [("w", 2.6), ("d", 1.0)], "TAPAS BAR", "dark blue-grey, varnished timber", ink="#c9a24a", z1=4.4, z2=7.1, h1=1.65, h2=1.35, w=1.05, nx=1, nz=1, rear=6.5, riser=.75, mull=2,
          finish=lambda F, b: (F.box("#6a6d70", .35, F.W * .62, 0, .7, .1), F.chimney(BR("#9a6a48"), F.W * .95, 4, 9.4, 11.4, .7, 1.3, 4)))
    # mansarded neighbour
    H = 9.3
    b = B(141, H, gy, D=8.5, rear=7.0, roof=("mansard", 2.6, "#2f3a4c", 0))
    F = b.F
    W = F.W
    facade(F, gy, H, [R(4.5, 1.65, 2, 1.05, nx=1, nz=2), R(7.1, 1.35, 2, 1.05, nx=1, nz=2)], zb=3.2)
    shop(F, 3.6, "#6d3422", "#4a2a20", [("w", 1.5), ("d", 1.0), ("w", 1.5)], "MUSIC BAR", "#d0522e", trim="#7a3c26", wall=gy, riser=.9, size=.36)
    for x in (.3, .7):
        F.box("#eceae4", W * x - .62, W * x + .62, H + .1, H + 1.75, -.35, 1.4, "FLRT", always=True)
        pwin(F, W * x, H + .3, 1.0, 1.3, nx=1, nz=1, y=.35)
    F.box("#4a535c", 0, W, H - .05, H + .15, .06, .2, "FKLRT", always=True)
    b.done("dark blue-grey, navy mansard")


def south_row_3():
    wt = RN("#ecebe5")
    # two halves of one broad low pediment
    H = 9.2
    pts = []
    for i, c, fas, parts, tx, ink in ((140, "#eceae4", "#2f6a45", [("d", .8), ("w", 2.4), ("d", .8)], "BOOKS", "#e8e4d4"), (139, "#1c1d1f", "#1f2022", [("w", 1.3), ("d", 1.0), ("w", 1.3)], "COFFEE ROOMS", "#c9a24a")):
        b = B(i, H, wt, D=8.5, rear=6.5)
        F = b.F
        W = F.W
        facade(F, wt, H, [R(4.6, 1.6, 2, 1.0, nx=2, nz=3, head="ped", hcol="#e4e1d6"), R(7.1, 1.25, 2, 1.0, nx=2, nz=2, head="lin", hcol="#e4e1d6")], zb=3.3)
        shop(F, 3.65, c, fas, parts, tx, ink, trim=c if i == 139 else "#dcdad2", dcol="#2f6a45" if i == 140 else c, wall=wt, lights=0, mull=1)
        if i == 139 and not K.FAR:
            for x in (.35, W * .34, W * .66, W - .35):
                F.cyl("#26282b", x, -.16, .4, 2.75, .09, .08, 8)
        # 139 is the left half as seen from the road, 140 the right: the slope runs up to their shared wall
        up = i == 139
        a, z = (0.0, W) if up else (W, 0.0)
        tri = [(0, H), (W, H), (W, H + 1.35)] if up else [(0, H), (W, H), (0, H + 1.35)]
        F.f(wt, [(x, 0, h) for x, h in tri])
        F.f(wt, [(x, .4, h) for x, h in tri[::-1]])
        F.beam("#e4e1d6", (a, .1, H + .08), (z, .1, H + 1.45), .24, .6, always=True)
        F.box("#e4e1d6", 0, W, H - .12, H + .08, .16, always=True)
        if up:
            F.box("#e4e1d6", 0, .5, H, H + .7, .1, .4, "FKLRT", always=True)
            F.cyl("#d9d5c8", .25, .15, H + .7, H + 1.1, .12, .2, 8)
            F.blob("#d9d5c8", .25, .15, H + 1.2, .2)
        b.done("half of the pedimented pair")
    plain(138, 9.7, RN("#eae9e3"), 3.5, "#2360b8", "#2a6cc6", [("w", 1.2), ("d", 1.0), ("w", 1.8)], "POST & PACKING", "white, strong blue shop", ink="#f0f2f6", z1=4.5, z2=7.2, w=1.0, nx=2, nz=3, rear=6.0, lights=0)
    def f137(F, b):
        F.f("#2f7fc0", [(.2, -1.0, 2.35), (F.W - .2, -1.0, 2.35), (F.W - .2, -.1, 2.95), (.2, -.1, 2.95)])
        F.f("#2a72ad", [(.2, -1.0, 2.1), (F.W - .2, -1.0, 2.1), (F.W - .2, -1.0, 2.35), (.2, -1.0, 2.35)])
        F.f("#255f90", [(F.W - .2, -.99, 2.33), (.2, -.99, 2.33), (.2, -.1, 2.92), (F.W - .2, -.1, 2.92)])
    plain(137, 9.4, RN("#cfc8ba"), 3.6, "#1f2733", "#26315a", [("w", 2.6), ("d", .9)], "BARBER", "grey-cream, blue awning", ink="#f0eee8", z1=4.5, z2=7.0, w=1.1, nx=0, nz=1, rear=5.5, finish=f137, size=.42, fh=.65, lights=0)
    plain(136, 9.6, RN("#eeece6"), 3.5, "#e3ddcb", "#e3d9bd", [("d", .8), ("d", .8), ("w", 2.2)], "SOLICITORS", "white, quoins", ink="#6a5a3a", z1=4.5, z2=7.2, w=1.0, nx=2, nz=3, head_="sur", hcol="#e2ddd0", quoin="#e2ddd0", cornice="#e6e2d6", rear=8.0, lights=0,
          goods=["#cfe0d2", "#dfe6dc"])


def kerak():
    """the one modern front of the south row"""
    cn, br = ("s2_rough", "#a9a69d"), BR("#7a4a3a")
    H = 9.7
    b = B(119, H, br, D=9, rear=7.0, fe=[(-659, 740.6), (-659.9, 737.3)] if False else None)
    F = b.F
    W = F.W
    facade(F, br, H, [], zb=3.4)
    a, c = .45, W - .45
    F.box(cn, a, c, 3.4, H - .1, .06, always=True)
    for z in (4.7, 7.4):
        F.rect("#8f9694", a + .05, c - .05, z, z + 1.35, -.07)
        for j in range(6):
            x0 = a + .1 + (c - a - .2) * j / 6
            x1 = a + .1 + (c - a - .2) * (j + 1) / 6
            F.rect(("rc_glass", "#ffb060" if K.rng.random() < .3 else "#000000"), x0 + .06, x1 - .06, z + .08, z + 1.27, -.085)
            F.rect("#6d7674", x0 + .06, x1 - .06, z + .85, z + .9, -.095)
    k = "#1f2021"
    facade(F, "#2c2d2e", 3.6, [R(.06, 2.4, xs=[.5], w=.85, kind="door", dcol="#e6e4dc", glazed=.8)], W - 1.25, W)
    shop(F, 3.6, k, k, [("d", 1.5), ("w", .9), ("w", .9), ("w", .9)], "CHARCOAL KITCHEN", "#cfccc2", x1=W - 1.25, trim="#2c2d2e", dcol="#6a3b2a", wall=br, lights=0, mull=1, fh=.75, size=.36)
    F.box("#8d8a82", 0, W, H - .1, H + .12, .08, .3, "FKLRT", always=True)
    b.done("1960s concrete bands")


def house_135():
    br = BR("#754537")
    H = 8.9
    b = B(135, H, br, D=9, rear=7.5, roof=("x", 3.2, TL("#5d4a40"), .1))
    F = b.F
    W = F.W
    facade(F, br, H, [R(4.3, 1.55, 3, .85, nx=1, nz=3, head="wedge", hcol="#8f5742"), R(6.9, 1.4, 3, .85, nx=1, nz=3, head="wedge", hcol="#8f5742")], zb=3.2)
    shop(F, 3.55, "#26282a", "#2b2d30", [("w", 1.8), ("d", .9), ("w", 1.2)], "BAKES & CAKES", "#cfc9ba", trim="#2f3134", wall=br, lights=0)
    F.box("#eceae2", W * .1, W * .9, H + .35, H + 1.9, -.5, 3.0, "FLRT", always=True)
    for j in range(3):
        pwin(F, W * (.23 + .27 * j), H + .55, 1.15, 1.15, nx=1, nz=0, y=.5)
    F.pipe(W - .1, .2, 8.6, "#e6e4dc")
    F.box("#eceae2", 0, W, H - .1, H + .12, .3, .1, "FKLRTB", always=True)
    b.done("dark red-brown house")


CR = "#e6dcc4"


def striped_gables():
    red = BR("#9a4a38")
    H = 11.2
    b = B(134, H, red, D=10, rear=9.0, cuts=(.5,))
    for F in b.fr:
        W = F.W
        two = [CR, "#9a4a38"]
        facade(F, red, H, [R(8.4, .9, xs=[.5], w=3.0, arch="seg", rise=1.35, nx=2, nz=1, stripe=two, sw=.55, lit=False)], zb=3.8, bands=[(4.1 + .55 * j, .24, CR) for j in range(13)])
        bay(F, W / 2, 2.9, .75, [(4.8, 1.9)], "#ecebe4", 4.35, 7.6, .6, "#e4e1d6", nx=0)
        gable(F, .1, W - .1, H, 4.0, "dutch", red, CR, wins=[(-.11, .7, .7, 1.2), (.11, .7, .7, 1.2)], stripes=[(.05, .2, CR), (.18, .2, CR), (.33, .2, CR), (.5, .2, CR), (.68, .16, CR), (.82, .14, CR)])
        for x in (.14, W - .14):
            F.box(red, x - .2, x + .2, 3.9, H + .9, .16, .2, "FLRT", always=True)
            F.cyl(CR, x, .0, H + .9, H + 1.5, .2, .04, 6)
    k = "#18191b"
    F = b.F
    shop(F, 4.0, k, k, [("d", .9), ("w", 2.4), ("d", .9), ("w", 2.4), ("w", .8)], "ANATOLIAN KITCHEN", "#c9a24a", trim="#222427", wall=red, mull=1, lights=1, riser=.75, size=.4, fh=.6, goods=["#c9a24a", "#8a6a2a"])
    F.dentils(k, .1, F.W - .1, 3.62, .28, .2, .14, .6)
    if not K.FAR:
        ox = [(.33, 2.0), (.76, 2.0)]
        for cx, hw in ox:                       # the gold lattice on the glass
            for j in range(9):
                x = F.W * cx - 1.05 + 2.1 * j / 8
                F.beam("#b8944e", (x, .06, .85), (x + (.26 if j % 2 else -.26) * (0 if j in (0, 8) else 1), .06, 1.45), .035, .02)
                F.beam("#b8944e", (x, .06, 2.2), (x + (.26 if j % 2 else -.26) * (0 if j in (0, 8) else 1), .06, 2.75), .035, .02)
    b.done("red-and-white striped gabled pair")
    # the narrow cousin next door
    H = 11.0
    b = B(123, H, red, D=10, rear=7.0)
    F = b.F
    W = F.W
    facade(F, red, H, [], zb=3.7, bands=[(4.1 + .6 * j, .24, CR) for j in range(11)])
    bay(F, W / 2, 3.2, .75, [(4.8, 1.8), (7.9, 1.7)], red, 4.2, 10.2, .65, "#8a4a38", "#e6dcc4", nx=0, head=CR, stripes=[(4.3, .24, CR), (6.75, .24, CR), (7.35, .24, CR), (9.75, .24, CR)])
    gable(F, .3, W - .3, H, 3.1, "ped", red, CR, wins=[(-.1, .5, .7, 1.0), (.1, .5, .7, 1.0)], stripes=[(.08, .2, CR), (.3, .2, CR), (.5, .16, CR)])
    shop(F, 3.9, "#2a2423", "#241f1f", [("w", 2.4), ("d", .9)], "SEAFRONT DINER", "#d0362e", trim="#332b2a", wall=red, lights=0, size=.42, fh=.7)
    coping(F, 0, W, H, CR)
    b.done("narrow striped front")


def arch_unit(F, H, wall, c1, c2, cream=CR, painted=False):
    """arcade type F, unit a: a very wide arched window with three small ones over it"""
    W = F.W
    w = min(W - 1.3, 4.3)
    r = min(w * .42, 1.7)
    ops = facade(F, wall, H, [R(5.0, 1.0, xs=[.5], w=w, arch="seg", rise=r, nx=0, nz=1, mull=(.24, .76), stripe=None if painted else [c1, c1, c2], sw=.42, sill=cream, lit=False), R(9.2, 1.6, xs=[.26, .5, .74], w=.85, nx=0, head="lin", hcol=cream, sill=cream)],
                 zb=3.9, bands=[(8.75, .16, cream, .05), (10.15, .1, cream), (11.4, .14, cream, .05), (4.55, .12, cream, .05)] + ([] if painted else [(5.35, .1, cream), (5.95, .1, cream)]))
    if not K.FAR:
        o = Op(W / 2, w, 5.0, 1.0, "seg", r)
        c = o.curve()
        for x in (.09, .17, .83, .91, .4, .5, .6):      # fine bars in the curved sides
            xx = o.x0 + o.w * x
            t = min(z for p, q in zip(c, c[1:]) if q[0] <= xx <= p[0] for z in (max(p[1], q[1]),))
            if x < .3 or x > .7:
                F.rect("#ecebe4", xx - .02, xx + .02, 5.0, t, .09)
        for z in (5.5, 6.45, 6.95):
            for s in (-1, 1):
                a, b_ = sorted((W / 2 + s * w * .26, W / 2 + s * w * (.5 if z < 6 else .43 if z < 6.6 else .34)))
                F.rect("#ecebe4", a, b_, z - .02, z + .02, .09)
        F.box(cream, W / 2 - .14, W / 2 + .14, o.top - .02, o.top + .5, .1)
        for s in (-1, 1):
            F.box(cream, W / 2 + s * w / 2 - .15, W / 2 + s * w / 2 + .15, 5.85, 6.1, .06)
    corn(F, 0, W, H, cream, .3, True)


def bay_unit(F, H, wall, cream=CR, rise=2.3):
    """arcade type F, unit b: a two-storey canted bay under a pointed gable"""
    W = F.W
    facade(F, wall, H, [], zb=3.9, bands=[(8.75, .16, cream, .05), (5.4, .12, cream), (6.6, .12, cream), (9.8, .12, cream), (10.6, .12, cream)])
    bay(F, W / 2, min(3.5, W - .8), .8, [(5.0, 1.95), (9.0, 1.75)], wall, 4.4, 11.3, .7, "#7d4636", cream, nx=0, head=cream, stripes=[(4.5, .16, cream), (7.4, .16, cream), (8.55, .2, cream), (11.0, .16, cream)])
    gable(F, .15, W - .15, H, rise, "pt", wall, cream, wins=[(-.09, .5, .5, .9), (.09, .5, .5, .9)], stripes=[(.62, .14, cream)], ball=False)
    if not K.FAR:                                             # a small iron balcony at its foot
        for z in (H + .15, H + .55):
            F.box(IRON, W / 2 - 1.0, W / 2 + 1.0, z, z + .05, .5, -.46, "FT")
        for j in range(9):
            F.rect(IRON, W / 2 - 1.0 + .25 * j - .015, W / 2 - 1.0 + .25 * j + .015, H + .15, H + .55, -.49)


def arcade():
    rb = BR("#8d4b37")
    c1, c2 = CR, "#8d4b37"
    H = 12.4
    # the all-white copy at the west end
    wt = RN("#ecebe5")
    b = B(124, 12.8, wt, D=10, rear=8.0)
    arch_unit(b.F, 12.8, wt, "#ecebe5", "#ecebe5", "#e2dfd3", True)
    shop(b.F, 4.0, "#8f8a80", "#2a2d31", [("w", 1.4), ("d", 1.1), ("w", 1.4)], "GIFTS & LINENS", "#c9b98a", trim="#6d6a64", dcol="#22242a", wall=wt, lights=0, riser=.35, fh=.65)
    b.done("white arcade unit")
    rb = BR("#7f5039")                         # a browner brick here than further on
    b = B(125, H, rb, D=10, rear=8.0, cuts=(.5,))
    e, w_ = b.fr
    arch_unit(e, H, rb, c1, c2)
    bay_unit(w_, H, rb)
    shop(e, 4.0, "#eceae3", "#efeee8", [("w", 3.0), ("d", .9)], "DELICATESSEN", "#b8322e", trim="#e4e2da", dcol="#26282a", wall=rb, lights=0, mull=1, riser=.6, fh=.75, size=.42)
    shop(w_, 4.0, "#1f2022", "#d9c04a", [("w", 1.6), ("d", 1.0), ("d", .9)], "COMMUNITY HALL", "#2a3a80", trim="#5d4a86", dcol="#232427", wall=rb, lights=0, fh=.7)
    b.done("arcade: arch unit and bay unit")
    rb = BR("#8d4b37")
    b = B(126, H, rb, D=10, rear=8.0)
    arch_unit(b.F, H, rb, c1, c2)
    shop(b.F, 4.1, "#7a2430", "#efeee8", [("w", 1.7), ("d", 1.3), ("w", 1.7)], "MARKET GROCER", "#b8322e", trim="#7a2430", wall=rb, lights=0, mull=0, riser=.8, fh=.85, size=.5, goods=["#6f9a3a", "#d8483a", "#e8a23a", "#c23b32", "#e8d24a"])
    b.done("arcade: arch unit, grocer")
    b = B(127, H, rb, D=10, rear=8.0)
    F = b.F
    bay_unit(F, H, rb)
    shop(F, 4.0, "#eceae3", "#e9e7e0", [("d", .9), ("w", 2.6)], "COFFEE HOUSE", "#3a2c26", trim="#f0eee8", wall=rb, lights=0, mull=4, riser=.8)
    if not K.FAR:
        F.hanging(F.W * .95, 4.7, .3, 1.0, .5, "#e9e7e0")
    b.done("arcade: bay unit, coffee house")
    # the long one, following the bend: arch, arch, bay, arch, bay, arch as seen from its east end... read west to east below
    b = B(132, H, rb, D=9, rear=8.0, cuts=(.18, .345, .51, .675, .84))
    n = len(b.fr)
    for j, F in enumerate(b.fr[::-1]):            # west to east
        if j == 5:
            corner_unit(F, H, rb, CR, "#2b2e32")
        elif j in (2, 4):
            bay_unit(F, H, rb)
        else:
            arch_unit(F, H, rb, c1, c2)
        k = "#33363a"
        shop(F, 3.9, k, "#3a3d42", [("w", 1), ("w", 1)] if j != 1 else [("w", 1.3), ("d", 1.4), ("w", 1.3)], "BUFFET ROOMS" if j in (0, 3) else "", "#b9bcc0", trim="#2b2e32", wall=rb, lights=0, mull=1, riser=.8, fh=1.0, size=.5, x0=1.5 if j == 5 else 0.0)
        F.box("#26282b", 0, F.W, 3.85, 4.1, .35, always=True)
        for x in (0.0,):
            F.box(rb, x - .15, x + .15, 4.0, H + .4, .12, .2, "FLRT", always=True)
        F.pots(F.W * .1, 3.5, H + 1.2, 3)
        F.box("#5b3a30", F.W * .1 - .6, F.W * .1 + .6, H - .2, H + 1.2, -3.2, 3.8, "FKLRT", always=True)
    b.done("long arcade on the bend")


# ================================================================== paving, kerbs and street things

PAVE_W, PAVE_E = -1164.0, -566.0


def stations(step=1.0):
    """points along the High Street's centre line: (x, z, road height, unit direction)"""
    pts = [ROAD[0][0] + (ROAD[0][2],)] + [s[1] + (s[3],) for s in ROAD]
    pts = [p for i, p in enumerate(pts) if i == 0 or math.hypot(p[0] - pts[i - 1][0], p[1] - pts[i - 1][1]) > 0.05]
    dirs = [(q[0] - p[0], q[1] - p[1]) for p, q in zip(pts, pts[1:])]
    dirs = [(a / math.hypot(a, b), b / math.hypot(a, b)) for a, b in dirs]
    out = []
    for i, d in enumerate(dirs):
        p, q = pts[i], pts[i + 1]
        n = max(1, int(math.hypot(q[0] - p[0], q[1] - p[1]) / step))
        for j in range(n):
            t = j / n
            e = dirs[max(i - 1, 0)] if j == 0 else d
            v = (d[0] + e[0], d[1] + e[1])
            L = math.hypot(*v)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, v[0] / L, v[1] / L))
    return out


def hit(o, n):
    """distance from the centre line along n to the nearest new front"""
    best = 99.0
    for a, b in FRONTS:
        ex, ez = b[0] - a[0], b[1] - a[1]
        det = n[0] * -ez + ex * n[1]
        if abs(det) < 1e-9:
            continue
        ax, az = a[0] - o[0], a[1] - o[1]
        t = (ax * -ez + ex * az) / det
        u = (n[0] * az - n[1] * ax) / det
        if t > 3.3 and -0.02 <= u <= 1.02:
            best = min(best, t)
    return best


def paving(x0, x1):
    S = [s for s in stations() if x0 <= s[0] <= x1 + 1.6]
    for side in (-1, 1):                                     # -1 north, 1 south
        P = []
        for x, z, e, dx, dz in S:
            n = (-dz * side, dx * side)
            P.append(((x, z), n, e, hit((x, z), n), (dx, dz)))
        for (o, n, e, w, d), (o2, n2, e2, w2, d2) in zip(P, P[1:]):
            c = ((o[0] + o2[0]) / 2, (o[1] + o2[1]) / 2)
            if side == 1 and c[0] < -1103:
                continue                                     # the raised pavement's side
            hs = [v for v in (w, w2) if v <= 14.5]
            D = max(hs) + 0.25 if hs else 5.35

            def pt(r, k):
                return (o2[0] + n2[0] * r, o2[1] + n2[1] * r) if k else (o[0] + n[0] * r, o[1] + n[1] * r)

            def mid(r):
                return tuple((pt(r, 0)[i] + pt(r, 1)[i]) / 2 for i in range(2))

            def ht(r, k):
                return ground(*pt(r, k)) if r > 3.9 else (e, e2)[k] + 0.145

            def quad(m, r0, h0, h0b, r1, h1, h1b, store=False):
                q = [(pt(r0, 0), h0), (pt(r0, 1), h0b), (pt(r1, 1), h1b), (pt(r1, 0), h1)]
                if side == 1:
                    q = q[::-1]
                if m:
                    K.face(m, [K.wpt(*p, h) for p, h in q])
                if store:
                    SOLID.append(["face", [[p[0], h, p[1]] for p, h in q]])

            if in_side(mid(3.6), 0.1) or in_side(mid(4.8), 0.1):
                continue
            col = ("s2_flag", (d[0] * 0.5 + 0.5, d[1] * 0.5 + 0.5, 0.0, 1.0))
            asph = "#54565a" if side == -1 and (c[0] < -1105 or -760 < c[0] < -712) else col
            rs = [3.5]
            while rs[-1] < D - 0.1:
                rs.append(min(D, rs[-1] + 0.9))
            kerb = "#8f8d86"
            quad(kerb, 3.24, e - 0.05, e2 - 0.05, 3.25, e + 0.15, e2 + 0.15)
            quad(kerb, 3.25, e + 0.15, e2 + 0.15, 3.5, e + 0.155, e2 + 0.155)
            if side == -1 and not in_side(mid(3.0), 1.0):
                for r in (2.82, 2.98):
                    quad("#c9a02c", r, e + 0.062, e2 + 0.062, r + 0.08, e + 0.062, e2 + 0.062)
            for r0, r1 in zip(rs, rs[1:]):
                if in_side(mid((r0 + r1) / 2), 0.0):
                    break
                quad(asph, r0, ht(r0, 0), ht(r0, 1), r1, ht(r1, 0), ht(r1, 1))
            if D > 5.4 and not K.FAR:                        # underfoot beyond the road's own level strip
                quad(None, 4.3, e + 0.02, e2 + 0.02, 5.2, e + 0.14, e2 + 0.14, True)
                r = 5.2
                while r < D - 0.05:
                    r2 = min(D, r + 1.8)
                    if in_side(mid((r + r2) / 2), 0.0):
                        break
                    quad(None, r, ht(r, 0), ht(r, 1), r2, ht(r2, 0), ht(r2, 1), True)
                    r = r2


def beside(x, side, d):
    """a point d metres from the centre line at about x, the way out from the road there, and the station"""
    s = min(stations(), key=lambda q: abs(q[0] - x))
    n = (-s[4] * side, s[3] * side)
    return (s[0] + n[0] * d, s[1] + n[1] * d), n, s


def item(name, fn):
    n0 = K.tris()
    fn()
    if not K.FAR:
        K.COUNT.append([name, K.tris() - n0])


def upright(x, side, d, w=1.0):
    p, n, s = beside(x, side, d)
    a, b = (p[0] - s[3] * w / 2, p[1] - s[4] * w / 2), (p[0] + s[3] * w / 2, p[1] + s[4] * w / 2)
    return Frame(a, b, (p[0] + n[0], p[1] + n[1]), ground(*p))


def cannon(x, side=-1, d=3.85):
    if in_side(beside(x, side, d)[0], 0.3):
        return
    f = upright(x, side, d, 0.4)
    for z0, z1, r0, r1 in ((-0.1, 0.12, .13, .12), (.12, .72, .1, .075), (.72, .78, .1, .1), (.78, .9, .085, .05)):
        f.cyl(IRON, .2, 0, z0, z1, r0, r1, 8, cap=z0 > .7)


def post(x, side=1, d=3.8):
    if in_side(beside(x, side, d)[0], 0.4):
        return
    f = upright(x, side, d, 0.4)
    f.cyl(IRON, .2, 0, -0.1, .98, .05, .045, 6)
    f.cyl(IRON, .2, 0, .78, .84, .07, .07, 6)
    f.cyl(IRON, .2, 0, .98, 1.06, .06, .02, 6)


def pillar_box(x, side=1, d=4.2):
    while in_side(beside(x, side, d)[0], 0.55):              # beside the side street's mouth, not in it
        x -= 0.3
    f = upright(x, side, d, 0.6)
    r = "#b3201c"
    f.cyl("#1b1c1e", .3, 0, -.1, .16, .27, .27, 12)
    f.cyl(r, .3, 0, .16, 1.38, .235, .235, 12, always=True)
    f.cyl(r, .3, 0, 1.38, 1.46, .3, .3, 12)
    f.cyl(r, .3, 0, 1.46, 1.58, .28, .08, 12)
    f.box("#15161a", .18, .42, 1.18, 1.23, .245)
    f.box("#e8e6de", .22, .38, .86, 1.06, .245)
    if not K.FAR:
        q = beside(x, side, d)[0]
        SOLID.append(["ring", [(q[0] + .25 * math.cos(a), q[1] + .25 * math.sin(a)) for a in [math.pi * j / 3 for j in range(6)]], f.y0 - .3, f.y0 + 1.5])


def shelter(x, side=1, d=5.3):
    f = upright(x, side, d, 3.8)
    k = "#1d1e20"
    for a in (0.0, 1.27, 2.53, 3.74):
        f.box(k, a, a + .06, 0, 2.35, 0, .06, "FKLR")
    for a in (0.0, 3.74):
        f.box(k, a, a + .06, 0, 2.3, 1.2, -1.14, "FKLR")
    for z in (.3, 2.2):
        f.box(k, 0, 3.8, z, z + .06, 0, .06, "FKTB")
    f.box(k, -.1, 3.9, 2.32, 2.46, 1.4, .15, "FKLRTB", always=True)
    f.rect("rc_clear", 0.06, 3.74, .36, 2.2, .03)
    f.box("#b3322c", .4, 3.4, .5, .57, .45, -.12, "FKLRT", always=True)
    f.box("#b3322c", .4, 3.4, .75, 1.05, .1, -.06, "FKLRT")
    for a in (.6, 3.1):
        f.box(k, a, a + .06, 0, .5, .32, -.2, "FKLR")
    if not K.FAR:
        q = [tuple(f.game(a, 0, 0)[i] for i in (0, 2)) for a in (0, 3.8)]
        SOLID.append(["wall", q[0], q[1], f.y0 - .3, f.y0 + 2.3])


def beacon(x, side, d=3.75):
    f = upright(x, side, d, .4)
    for j in range(8):
        f.cyl("#17181a" if j % 2 else "#e9e8e2", .2, 0, .34 * j, .34 * (j + 1), .05, .05, 8, cap=j == 7, always=True)
    f.cyl("#e8962a", .2, 0, 2.72, 2.86, .08, .17, 10, cap=False)
    f.cyl("#e8962a", .2, 0, 2.86, 3.0, .17, .15, 10, cap=False)
    f.cyl("#e8962a", .2, 0, 3.0, 3.1, .15, .03, 10)


def zebra(x):
    s = min(stations(), key=lambda q: abs(q[0] - x))
    y = s[2] + .064
    for j in range(5):
        c = -2.6 + 1.3 * j
        q = [(-1.3, c - .33), (1.3, c - .33), (1.3, c + .33), (-1.3, c + .33)]
        P = [(s[0] + s[3] * a - s[4] * b, s[1] + s[4] * a + s[3] * b) for a, b in q]
        K.face("#dedcd4", [K.wpt(*p, y) for p in P[::-1]])


def lamp(x, side, d=3.95, h=6.2):
    """a black column with a swan neck and a lantern"""
    f = upright(x, side, d, .4)
    f.cyl(IRON, .2, 0, -.1, 1.1, .1, .09, 8, always=True)
    f.cyl(IRON, .2, 0, 1.1, h, .055, .04, 8, always=True)
    f.beam(IRON, (.2, 0, h), (.2, -.5, h + .35), .05)
    f.beam(IRON, (.2, -.5, h + .35), (.2, -1.0, h + .1), .05)
    f.cyl(IRON, .2, -1.0, h - .02, h + .12, .2, .05, 8)
    f.cyl("rc_lamp", .2, -1.0, h - .3, h - .02, .1, .17, 8, cap=False)
    f.f("rc_lamp", [(.2 + .1 * math.cos(a), -1.0 - .1 * math.sin(a), h - .3) for a in [math.pi * j / 4 for j in range(8)]])
    if not K.FAR:
        g = f.game(.2, -1.0, h - .3)
        K.LAMPS.append([round(v, 2) for v in g] + [round(-f.dn[0], 3), round(f.dn[1], 3)])


def stop_post():
    f = upright(-980, -1, 4.0, .4)
    f.cyl("#8f9496", .2, 0, -.1, 2.7, .04, .04, 6)
    f.box("#e6e4dc", .0, .4, 2.2, 2.7, .03, .03, "FKLRT")


def carpark():
    """low walls smothered in shrubs, north side"""
    for a, b in ((-762.5, -749.0), (-741.0, -731.0), (-729.0, -714.5)):
        p, q = beside(a, -1, 6.3)[0], beside(b, -1, 6.3)[0]
        if not any(in_side((p[0] + (q[0] - p[0]) * t / 6, p[1] + (q[1] - p[1]) * t / 6), .3) for t in range(7)):
            rail_run([p, q], 0, wall=BR("#7a4c3c"), wh=.7, gap=0, ww=.3)
        f = Frame(p, q, beside((a + b) / 2, -1, 9)[0], ground(*p))
        for j in range(int(f.W * 1.7)):
            at = (j + K.rng.random()) / 1.7
            v = f.game(at, 1.0, 0)
            if in_side((v[0], v[2]), 1.1):
                continue
            bush(f, at, .5 + K.rng.random() * 1.0, .8 + K.rng.random() * .6, .75 + .45 * K.rng.random(), K.rng.choice(["#3f5a30", "#4d6b38", "#5b7a40", "#6b7c3c", "#35502c"]))


def yard(x0, x1, z0, z1, mat="#4f5154", s=1.0):
    """made ground between buildings and streets, square by square, leaving out streets and buildings"""
    def inside(q, r):
        c = False
        for a, b in zip(r, r[1:] + r[:1]):
            if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
                c = not c
        return c
    rings = [r for r, t in BLD if any(x0 - 30 < p[0] < x1 + 30 for p in r)]
    ok = lambda i, j: (lambda m: not (in_side(m, .15) or road_at(m)[0] < 5.4 or any(inside(m, r) for r in rings)))((x0 + (i + .5) * s, z0 + (j + .5) * s))
    nx = int((x1 - x0) / s)
    for j in range(int((z1 - z0) / s)):
        i = 0
        while i < nx:
            if not ok(i, j):
                i += 1
                continue
            k = i + 1
            while k < min(nx, i + 3) and ok(k, j):
                k += 1
            a, b, c = x0 + i * s, x0 + k * s, z0 + j * s
            K.face(mat, [K.wpt(*p, max(ground(*p), surf(p[0], p[1], 1.5) + .03) + .01) for p in ((a, c + s), (b, c + s), (b, c), (a, c))])
            i = k


def patch(q, hs, mat=("s2_flag", (1.0, 0.5, 0.0, 1.0))):
    """a piece of paving by hand: four points anticlockwise from above, their heights"""
    K.face(mat, [K.wpt(*p, h) for p, h in zip(q, hs)])
    if not K.FAR:
        SOLID.append(["face", [[p[0], h, p[1]] for p, h in zip(q, hs)]])


def bend_paving():
    """the mouth of the passage at the bend, where the map's street ends and the game's strips lie at odds"""
    patch([(-573.8, 694.4), (-565.0, 694.4), (-565.0, 691.7), (-573.8, 691.7)], (8.15, 8.15, 8.12, 8.12))
    patch([(-565.0, 694.6), (-557.0, 695.0), (-557.0, 692.5), (-565.0, 691.7)], (8.15, 8.13, 8.13, 8.12))
    patch([(-573.0, 691.7), (-568.9, 691.7), (-568.9, 688.3), (-573.0, 688.3)], (8.12, 8.12, 7.62, 7.62))
    # the foot of the arcade's round corner, where the side street's bank breaks through
    cover(-583.0, -575.0, 701.0, 706.5, more=-.5)


def cover(x0, x1, z0, z1, s=.5, more=.1):
    """paving that follows whatever ground the game has there, square by square"""
    for i in range(int((x1 - x0) / s)):
        for j in range(int((z1 - z0) / s)):
            a, c = x0 + i * s, z0 + j * s
            m = (a + s / 2, c + s / 2)
            if road_at(m)[0] > 3.6 and not in_side(m, more):
                K.face(("s2_flag", (1.0, 0.5, 0.0, 1.0)), [K.wpt(*p, surf(*p, .55) + .03) for p in ((a, c + s), (a + s, c + s), (a + s, c), (a, c))])

def gate_steps():
    """a broad stone landing and steps in front of the gate in the bank's wall, over the game's own steep path there"""
    f = Frame((-1003.0, 753.3), (-1009.6, 751.8), (-1008, 760), 6.35)
    for top, out in ((1.52, 2.0), (1.14, 2.35), (.76, 2.7), (.38, 3.05)):
        f.box(ST("#8f7a50"), .05, f.W - .05, -.5, top - .1, out - .03, .1, "FLR", always=True)
        f.box("#c9c3b4", 0, f.W, top - .1, top, out, .1, "FLRT", always=True)
    if not K.FAR:
        q = [tuple(f.game(x, y, 0)[k] for k in (0, 2)) for x, y in ((0, 0), (f.W, 0), (f.W, -2.0), (0, -2.0))]
        SOLID.append(["ring", q, 5.8, 6.35 + 1.52])


def raised_edge():
    """the old brick wall and railings between the road and the forecourt of the church centre"""
    pts = [beside(-1160 + 2.5 * j, 1, 5.55)[0] for j in range(21)]
    for p, q in zip(pts, pts[1:]):
        if not any(in_side((p[0] + (q[0] - p[0]) * t / 5, p[1] + (q[1] - p[1]) * t / 5), .4) for t in range(6)):
            rail_run([p, q], 1.1, wall=BR("#7d5544"), wh=.75, gap=.26, spikes=False)

def tree(x, z, h, r, col="#3c5730", slim=False):
    y = terr(x, z)
    f = Frame((x - .5, z), (x + .5, z), (x, z - 1), y)
    f.cyl("#4a3b2e", .5, 0, -.3, h * .4, .16, .1, 6, always=True)
    if slim:                                                 # a clipped-looking column of a conifer
        for j in range(5):
            bush(f, .5, 0, h * (.2 + .17 * j), r * (1.0 - .13 * j), col, 1.5)
    else:
        for j in range(7):
            a = j * 2.4
            bush(f, .5 + r * .5 * math.cos(a), r * .5 * math.sin(a), h * (.5 + .07 * j), r * .6, col, .9)


def trees_w():
    for x, z, h, r in ((-1157.0, 699.5, 9.0, 1.3), (-1154.5, 692.5, 9.5, 1.3), (-1152.6, 687.5, 8.5, 1.2)):
        tree(x, z, h, r, "#2f4a2a", True)
    for x, z in ((-1149.8, 698.2), (-1147.6, 696.2), (-1151.8, 695.2)):
        f = Frame((x - .5, z), (x + .5, z), (x, z - 1), terr(x, z))
        bush(f, .5, 0, 1.0, 1.5, "#4d6b38", .9)


def ivy_tree():
    """the large tree with orange-brown seeds beside the grey-blue shop, over a wall buried in ivy"""
    p, n, s = beside(-709.6, -1, 7.2)
    tree(p[0], p[1], 8.6, 3.3, "#4f6a34")
    f = upright(-709.6, -1, 6.2, 4.4)
    for j in range(9):
        q = f.game(.2 + 4.0 * j / 8, .5 + .5 * (j % 2), 0)
        if not in_side((q[0], q[2]), .5):
            bush(f, .2 + 4.0 * j / 8, .5 + .5 * (j % 2), .5 + 1.0 * (j % 3) / 2, .95, K.rng.choice(["#35502c", "#3f5a30", "#41602f"]), 1.15)
    for j in range(5):                                       # the seeds
        a = j * 2.4
        bush(f, 2.5 + 2.3 * math.cos(a), .4 + 2.0 * math.sin(a), 4.6 + .7 * j, .8, "#9a6a3a")


def props_w():
    item("shrubs and conifers by the flats", trees_w)
    item("black cannon bollards", lambda: [cannon(-1090 + 2.6 * j) for j in range(18) if not -1072 < -1090 + 2.6 * j < -1064])
    item("pillar box", lambda: pillar_box(-1089.6, 1, 4.6))
    item("bus shelter", lambda: shelter(-1008.5))
    item("swan-neck lamp", lambda: lamp(-1155, -1))
    item("bus stop post", stop_post)
    item("wall and railings of the raised pavement", raised_edge)
    item("stone steps up to the gate", gate_steps)


def props_e():
    item("car park and corner surfaces", lambda: (yard(-762, -711, 690, 736), yard(-629, -619, 672, 698, "#8d877b")))
    item("paving at the bend", bend_paving)
    item("big tree over a mass of ivy", ivy_tree)
    item("row of black posts", lambda: [post(-750 + 3.0 * j) for j in range(37)])
    item("pillar box", lambda: pillar_box(-758.5, 1, 4.3))
    item("black lamp", lambda: lamp(-764.5, 1, 4.0, 7.2))
    item("black lamp", lambda: lamp(-634, 1, 4.0, 7.2))
    item("zebra crossing with beacons", lambda: (zebra(-598), beacon(-596.4, -1), beacon(-599.6, 1)))
    item("car park walls and shrubs", carpark)


# ================================================================== the buildings done again after the Street View check

def blk(F, mat, x0, x1, a, b, z0, z1, cap="s2_flat", front=False, solid=True):
    """a block standing in a front's own measure: x0..x1 along it, a..b into the plot; its street wall is left out
    unless front is True. Returns that wall's frame and the four corners."""
    g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
    q = [g(x0, a), g(x1, a), g(x1, b), g(x0, b)]
    K.body(mat, q, F.y0 + z0, F.y0 + z1, skip=[] if front else [(q[0], q[1])], cap=cap)
    if solid and not K.FAR:
        SOLID.append(["ring", q, F.y0 + z0, F.y0 + z1])
    return Frame(q[0], q[1], g((x0 + x1) / 2, b), F.y0), q


def flats_n1():
    """three storeys of flats behind the trees: buff brick over a red ground storey, two hipped roofs"""
    red, buff = BR("#a5573c"), BR("#bd935f")
    b = B(10, 7.6, buff, D=40, fe=[(-1147.3, 681.8), (-1147.7, 683.4)], roof=("flat",), y0=ground(-1147, 684))
    ring = b.ring
    for a, c in zip(ring, ring[1:] + ring[:1]):
        L = math.hypot(c[0] - a[0], c[1] - a[1])
        if L < 0.5:
            continue
        f = Frame(a, c, (-1149.5, 674.5), b.y0)
        f.rect(red, 0, f.W, -2.0, 2.55, -0.02)
        f.box(red, 0, f.W, 4.95, 5.15, 0.03)
        if L < 3.5:
            continue
        n = max(1, int(L / 3.0))
        for z in (0.7, 3.2, 5.75):
            for j in range(n):
                pwin(f, L * (j + 0.5) / n, z, 1.5, 1.25, nx=1, nz=0, y=-0.03)
    for q in ([(-1159.5, 672.4), (-1151.4, 680.6), (-1142.6, 673.1), (-1150.8, 664.4)], [(-1147.4, 682.9), (-1139.6, 685.3), (-1136.9, 676.3), (-1144.9, 673.6)]):
        c = (sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4)
        q = [(c[0] + (p[0] - c[0]) * 1.06, c[1] + (p[1] - c[1]) * 1.06) for p in q]
        K.roof(SL("#5d5650"), None, q, b.y0 + 7.55, 2.5, "hip")
        K.face("#e4e0d6", [K.wpt(*p, b.y0 + 7.54) for p in K._ccw(q)[::-1]])
    b.done("flats behind the trees")


def leaded(F, x, z, w, h, col, y=0.0, lights=3, rows=3):
    """a stone or timber window of several lights with small panes"""
    if K.FAR:
        F.rect(("rc_glass", "#000000"), x - w / 2, x + w / 2, z, z + h, y - 0.03)
        return
    F.rect(("rc_glass", K.rng.choice(["#000000", "#ffb060"])), x - w / 2, x + w / 2, z, z + h, y - 0.012)
    for j in range(lights + 1):
        a = x - w / 2 + w * j / lights
        F.box(col, a - 0.05, a + 0.05, z, z + h, 0.05 - y, y, "FLR")
    for zz in (z, z + h):
        F.box(col, x - w / 2 - 0.05, x + w / 2 + 0.05, zz - 0.05, zz + 0.05, 0.06 - y, y, "FTB")
    for j in range(1, rows):
        F.rect("#8c9296", x - w / 2, x + w / 2, z + h * j / rows - 0.01, z + h * j / rows + 0.01, y - 0.03)
    for j in range(lights):
        a = x - w / 2 + w * (j + 0.5) / lights
        F.rect("#8c9296", a - 0.01, a + 0.01, z, z + h, y - 0.03)


def foreland():
    """The North Foreland: rough stone ground storey, white above, three low storeys, and a one-storey wing on its west"""
    H, G1 = 7.3, 2.45
    wt, rag, st = PT("#ebe9e2"), ("s2_rag", "#c2b498"), "#cfb98e"
    b = B(37, 3.6, ST("#a88a52"), D=8.5, rear=3.6, cuts=(0.33,))
    f, F = b.fr
    W = F.W
    e, q = blk(F, wt, 0, W, 0, 8.0, 3.5, H, cap=None)
    K.roof(TL("#4e4640"), wt, q, b.y0 + H, 1.7, "x", over=.2)
    # the wing: a door and two stone windows under a plain white parapet, its flank to the lane in stock brick
    facade(f, rag, G1, [R(.05, 2.05, xs=[.16], w=.95, kind="door", dcol="#2a2a28", head="sur", hcol=st)])
    for x in (.45, .82):
        leaded(f, f.W * x, .75, 1.25, 1.3, st, lights=2, rows=4)
        f.box(st, f.W * x - .75, f.W * x + .75, 2.08, 2.2, .05)
    f.rect(wt, 0, f.W, G1, 3.75)
    f.box(wt, 0, f.W, 3.55, 3.75, .02, .3, "FKLRT", always=True)
    f.box("#d9d5ca", 0, f.W, G1 - .05, G1 + .08, .06)
    K.roof(SL("#55585c"), None, [tuple(f.game(x, yy, 0)[k] for k in (0, 2)) for x, yy in ((-.15, .9), (f.W, .9), (f.W, 8.4), (-.15, 8.4))], b.y0 + 3.6, 1.7, "hip")
    f.chimney(ST("#a88a52"), .6, 5.5, 3.6, 6.0, .7, .7, 2)
    # the main part, ground storey in stone: a shallow bay, the door in its case, a window
    facade(F, rag, G1, [R(.05, 2.1, xs=[.565], w=1.0, kind="door", dcol="#1f2423", head="sur", hcol=st)])
    F.box(rag, W * .13, W * .43, -.6, G1 + .02, .32, 0, "FLRT", always=True)
    leaded(F, W * .28, .75, W * .25, 1.45, st, -.32, 4, 4)
    F.box("#8d9290", W * .12, W * .44, G1, G1 + .12, .42, 0, "FLRTB")
    leaded(F, W * .82, .75, 1.5, 1.4, st, 0, 2, 4)
    F.box(st, W * .565 - .8, W * .565 + .8, 2.15, 2.45, .1)
    F.box(st, W * .565 - .45, W * .565 + .45, 2.45, 3.1, .1)
    if not K.FAR:
        poly(F, "#3b4f86", [(W * .565 - .2, 2.65), (W * .565, 2.45), (W * .565 + .2, 2.65), (W * .565 + .2, 3.0), (W * .565 - .2, 3.0)], 0.13)
        poly(F, "#8c3a34", [(W * .565 - .2, 2.82), (W * .565 + .2, 2.82), (W * .565 + .2, 3.0), (W * .565 - .2, 3.0)], 0.135)
    # white upper storeys: leaded casements, then small ones between open shutters
    facade(F, wt, H, [], zb=G1)
    F.box(wt, W * .28 - 1.0, W * .28 + 1.0, 3.2, 4.5, .22, 0, "FLRTB", always=True)
    leaded(F, W * .28, 3.3, 1.7, 1.1, "#d9d6cb", -.22, 3, 4)
    leaded(F, W * .73, 3.3, 1.75, 1.2, "#4a4d4c", 0, 3, 4)
    F.box("#dedbd0", W * .73 - 1.0, W * .73 + 1.0, 3.17, 3.27, .1)
    F.box("#23282a", W * .73 - 1.15, W * .73 + 1.2, 4.72, 5.2, .06)
    for x in (.3, .76):
        leaded(F, W * x, 5.5, 1.15, 1.2, "#3b3b38", 0, 3, 4)
        for s in (-1, 1):
            a = W * x + s * .62
            F.f("#8ba292", [(a, -.02, 5.45), (a + s * .42, -.3, 5.45), (a + s * .42, -.3, 6.75), (a, -.02, 6.75)][::s])
            F.f("#768b7c", [(a, -.02, 5.45), (a + s * .42, -.3, 5.45), (a + s * .42, -.3, 6.75), (a, -.02, 6.75)][::-s])
    F.box("#1e2422", .08, .85, 3.6, 6.3, .07)
    F.box("#2a2826", .95, W - .75, H - .08, H + .1, .35, .1, "FKLRTB", always=True)
    F.box(wt, 0, 1.0, H - .3, H + .45, .02, .5, "FKLRT", always=True)
    F.box("#2a2826", -.03, 1.03, H + .45, H + .53, .06, .5, "FKLRT")
    F.box(wt, W - .75, W, H - .3, H + .75, .02, 1.0, "FKLRT", always=True)
    F.pipe(W - .08, .2, H - .2, "#26282a")
    F.text("THE NORTH FORELAND", W * .73, 4.96, .08, .2, "#c9b98a", 2.1)
    if not K.FAR:
        F.hanging(W * .47, 5.7, .5, .75, 1.0, "#1d2a27", "THE NORTH FORELAND", size=.13)
    F.chimney("#d8c9a4", W * .3, 4.0, H + 1.0, H + 2.5, .7, .6, 2)
    b.done("The North Foreland")
    # the low rendered wall, railings and green cabinets between the lane and the wing
    n0 = K.tris()
    rail_run([(-1098.6, 703.0), (-1102.0, 714.9), (-1096.6, 716.3)], .95, wall=RN("#c9ab84"), wh=.6)
    for x, z, w, h in ((-1100.2, 716.35, 1.5, 1.25), (-1098.4, 716.8, 1.3, 1.1)):
        g = Frame((x - w / 2, z - .2), (x + w / 2, z + .2), (x, z - 2), ground(x, z))
        g.box("#4c5f45", 0, w, -.3, h, .25, .25, "FKLRT", always=True)
        g.box("#3d4d38", w / 2 - .02, w / 2 + .02, .05, h - .1, .262, -.24)
    if not K.FAR:
        K.COUNT.append(["wall, railings and cabinets by the lane (not mapped)", K.tris() - n0])


def blue_white():
    wt, bl = PT("#edebe4"), "#2c4fa6"
    H = 9.4
    b = B(36, H, wt, D=9, rear=6.5)
    F = b.F
    W = F.W
    facade(F, wt, H, [R(4.25, 1.6, xs=[.31, .61], w=.95, arch="seg", rise=.2, nx=1, nz=2, sill=bl), R(7.1, 1.35, xs=[.31, .61], w=1.0, arch="seg", rise=.15, nx=1, nz=1, sill=bl)], zb=3.0, bands=[(6.55, .12, bl, .05), (3.72, .1, bl, .05)])
    facade(F, wt, 3.0, [R(.85, 1.5, xs=[.27], w=W * .31, nx=6, nz=5, col="#f2f0ea"), R(.12, 2.35, xs=[.625], w=W * .2, kind="shut", dcol="#a9a49a"), R(.8, 1.55, xs=[.82], w=W * .14, nx=1, nz=3, col="#f2f0ea")])
    F.box(bl, 0, W, -.6, .3, .06, faces="FT")
    F.box(bl, 0, W, H - .2, H + .12, .25, .3, "FKLRTB", always=True)
    F.text("LANTERN KITCHEN", W * .46, 3.5, .04, .3, "#b89a52", W * .8)
    F.box("#f0eee6", W * .2, W * .74, 3.95, 4.02, .32)
    F.flowers(W * .2, W * .74, 4.2, .1)
    if not K.FAR:
        n, x0, x1 = 18, .15, W - .1
        for j in range(n):
            a, c = x0 + (x1 - x0) * j / n, x0 + (x1 - x0) * (j + 1) / n
            m = "#dba884" if j % 2 else "#ecd3b8"
            F.f(m, [(a, -1.0, 2.6), (c, -1.0, 2.6), (c, -.02, 3.25), (a, -.02, 3.25)])
            F.f(m, [(a, -1.0, 2.35), (c, -1.0, 2.35), (c, -1.0, 2.6), (a, -1.0, 2.6)])
            F.f("#9a7a62", [(c, -.98, 2.58), (a, -.98, 2.58), (a, -.02, 3.2), (c, -.02, 3.2)])
        F.lantern(.12, 3.7, .35, .7)
        F.lantern(W - .12, 3.7, .35, .7)
    b.done("blue-and-white restaurant")


def store60():
    """the 1960s store: one long front of 39 m with a window band nearly its whole length, glass between white piers below,
    a passage through the middle, and a taller block with two window strips"""
    br, wh = BR("#8f5540"), "#dedcd4"
    y = ground(-868, 744)
    P, M, Q = (-881.9, 742.7), (-862, 741.3), (-842.7, 740.1)
    b = B(91, 3.7, br, D=60, fe=[(-834, 741.7), (-842.6, 742.2)], y0=y, low=3.2, also=[(P, M), (M, Q)])
    f = Frame(P, Q, (-862, 730), y)
    W = f.W
    e, q = blk(f, br, 0, W, 0, 12.0, 3.3, 7.8)
    g2 = [(-859.4, 701.7), (-876.6, 702.4), (-880.9, 731.3), (-858.6, 730.5)]
    K.body(br, g2, y + 3.4, y + 7.4, cap="s2_flat")
    if not K.FAR:
        SOLID.append(["ring", g2, y + 3, y + 7.4])
    a, z0, z1 = W * .07, 4.35, 6.75
    f.rect(br, 0, W, z1, 7.8)
    f.rect(br, 0, a, 3.3, z1)
    f.rect(br, a, W, 3.3, z0)
    f.rect(("rc_glass", "#33302a"), a, W, z0, z1, .05)
    f.rect("#8f9a9b", a, W, z0 + .05, z1 - .65, .04)              # pale blinds behind the narrow lights
    for j in range(31):
        x = a + (W - a) * j / 30
        f.box("#c3c6c3", x - .035, x + .035, z0, z1, .03, .05, "FLR")
        if j % 6 == 3 and not K.FAR:
            f.rect("#7d4e3c", x - .02, x + .02, z0, z1, -.04)
    for z in (z0 - .05, z1 - .62, z1 - .02):
        f.box("#c9cbc7", a, W, z, z + .07, .05)
    f.box("#cfcbc2", 0, W, 7.8, 7.92, .1, .3, "FKLRT", always=True)
    # ground storey: left shop, passage, right shop
    p0, p1, top = W * .535, W * .62, 2.75
    f.box("#cbc8bf", 0, W, 3.25, 3.42, .9, 0, "FLRTB", always=True)
    f.box(wh, 0, p0 - .1, top, 3.25, .2, 0, "FLRB", always=True)
    f.box("#ecebe6", p1, W, top, 3.25, .25, 0, "FLRB", always=True)
    f.rect("#a9a69d", p0 - .1, p1, top, 3.3, -.02)

    def glaze(x0, x1, n, sill, pier):
        w = (x1 - x0) / n
        f.rect(wh, x0, x1, -1.5, sill)
        for j in range(n):
            o = Op(x0 + w * (j + .5), w - pier, sill, top - sill)
            f.wall(wh, x0 + w * j, x0 + w * (j + 1), sill, top, [o], t=.1)
            f.display(o, .1, "#6b675e", ["#a84a3c", "#d8c48a", "#5a7f8c", "#e6e0d2", "#6f8a52"], .9)
            f.bars(o, "#d6d8d4", .1, 1, 0, .05)
    glaze(0, p0 - 3.3, 6, .12, .3)
    o = Op(p0 - 1.7, 2.6, .1, 2.2)                                 # the glazed lobby beside the passage
    f.wall("#c9cbc8", p0 - 3.3, p0 - .1, -1.5, top, [o], t=.1)
    f.pane(("rc_glass", "#33302a"), o, .1)
    f.rect("#a9bdbb", o.x0 + .1, o.x1 - .1, .3, 2.1, .08)
    f.bars(o, "#eceae4", .1, 3, 1, .07)
    # the passage goes in under the first floor
    f.f("#8d8a82", [(p0 - .1, 0, -1), (p0 - .1, 6.0, -1), (p0 - .1, 6.0, top), (p0 - .1, 0, top)][::-1])
    f.f(wh, [(p1, 0, -1), (p1, 6.0, -1), (p1, 6.0, top), (p1, 0, top)])
    f.rect("#33231d", p0 - .1, p1, -1, top, 6.0)
    f.f("#77746d", [(p0 - .1, 6, top), (p1, 6, top), (p1, 0, top), (p0 - .1, 0, top)])
    for j in range(12):
        x = p0 + (p1 - p0) * j / 12
        f.box("#5a3a2c", x, x + .2, 0, 1.6, -2.4, 2.44, "FK")
    x1 = W - .15
    o = [Op(p1 + .35 + 2.0 * .5 + 0 * 2.3 + .4, 2.6, .45, 2.0)]
    s = (x1 - p1) / 4.0
    f.rect(wh, p1, W, -1.5, .45)
    for j in range(4):
        o = Op(p1 + s * (j + .5), s - .35, .45 if j != 2 else .1, top - .15 - (.45 if j != 2 else .1))
        f.wall("#eceae4", p1 + s * j, p1 + s * (j + 1) + (.15 if j == 3 else 0), .1 if j == 2 else .45, top, [o], t=.1)
        f.pane(("rc_glass", "#33302a"), o, .1)
        f.rect("#93aaa7", o.x0, o.x1, o.z0 + .5, o.z1, .09)       # whitened glass
        f.bars(o, "#eceae4", .1, 3 if j == 2 else 0, 0, .09)
    # the taller block
    t, q = blk(Frame((-842.6, 742.2), (-834, 741.7), (-838, 735), y), br, 0, 8.61, 0, 13.6, 3.5, 11.2)
    w = t.W
    facade(t, br, 11.2, [], zb=3.75)
    for c, d in ((.29, .24), (.76, .24)):
        x0, x1 = w * (c - d / 2), w * (c + d / 2)
        t.box("#a99f8a", x0 - .15, x1 + .15, 10.05, 10.2, .04)
        t.rect(("rc_glass", "#ffb060"), x0, x1, 4.3, 10.05, -.02)
        t.rect("#8f9a9b", x0, x1, 7.75, 9.95, -.025)
        t.rect("#c2bdb6", x0, x1, 6.55, 7.6, -.03)
        for x in (x0, (x0 + x1) / 2, x1):
            t.box("#d5d6d2", x - .045, x + .045, 4.3, 10.05, .07, faces="FLR")
        for z in (4.3, 5.4, 6.5, 7.65, 8.8, 10.0):
            t.box("#d5d6d2", x0, x1, z - .04, z + .04, .07, faces="FTB")
    t.box("#cfcbc2", 0, w, 11.2, 11.32, .08, .3, "FKLRT", always=True)
    facade(t, wh, 3.75, [R(.05, 2.6, xs=[.27], w=w * .42, kind="shut", dcol="#a3a39e")])
    t.box("#eceae4", 0, w, 2.75, 3.75, .18, 0, "FLRTB", always=True)
    t.box("#e6e4dc", w * .5, w * .57, -.5, 2.75, .2)
    for c in (.68, .89):
        t.rect("#9db2ae", w * (c - .09), w * (c + .09), .45, 2.55, -.02)
        t.box("#eceae4", w * c - .85, w * c - .78, .4, 2.6, .05)
    b.done("1960s store")


def prince():
    """the Prince of Orange, now a takeaway: green glazed brick below a carved name band, orange brick above, a small gable"""
    org, gz, sn = BR("#b85c38"), ("s2_glaze", "#7b8471"), "#b9b19c"
    dk = "#8e4329"
    H = 10.9
    b = B(89, H, org, D=11, rear=8.0, also=())
    F = b.fr[0]
    W = F.W
    ar = dict(arch="round", nx=0, nz=1, head="arch", hcol="#c27a56", col="#e9e6dc")
    p = .075                                       # half the distance between the two lights of a pair
    facade(F, org, H, [R(5.0, 1.75, xs=[.14, .46 - p, .46 + p, .77 - p, .77 + p], w=.98, **ar), R(8.15, 1.35, xs=[.14, .46, .77], w=1.35, nx=3, nz=1, sill=dk, col="#e9e6dc")],
           zb=4.35, bands=[(7.35, .16, dk, .1), (7.75, .14, "#c57048", .05), (10.0, .12, dk, .06)])
    for x in (.46, .77):                           # the stone shaft between the paired lights
        F.box("#c9a78c", W * x - .1, W * x + .1, 5.0, 6.9, .06)
        F.box(dk, W * x - .14, W * x + .14, 7.2, 7.6, .14)
    for x in (.02, .29, .62, .95):
        F.box(org, W * x - .16, W * x + .16, 5.0, H, .1, 0, "FLR", always=True)
        F.box(dk, W * x - .28, W * x + .28, 5.35, 5.6, .3)
    corn(F, 0, W, H, dk, .25, True)
    gable(F, W * .27, W * .82, H, 2.0, "tri", org, dk, .3, wins=[(0, .75, .95, .6)], ball=False)
    K.roof(TL("#6a4a3a"), None, [tuple(F.game(x, yy, 0)[k] for k in (0, 2)) for x, yy in ((0, .3), (W, .3), (W, 10.5), (0, 10.5))], b.y0 + H, 1.5, "hip")
    # ground storey: the big three-part arch and the door under its small balustraded hood
    cx, ww = W * .645, W * .56
    o = Op(cx, ww, .75, 1.55, "seg", 1.45)
    F.wall(gz, 0, W, -.6, 4.35, [o, Op(W * .16, 1.15, .12, 2.3)], t=.2, reveal=sn)
    gr = "#2f6b41"
    F.pane(("rc_glass", "#ffb060"), o, .2)
    F.frame(o, gr, .2, .1, .06)
    if not K.FAR:
        F.box(sn, o.x0, o.x1, 2.22, 2.42, .05, .2, "FTB")
        for s in (-1, 1):
            F.box(sn, cx + s * ww * .26 - .1, cx + s * ww * .26 + .1, .75, 2.3, .04, .2, "FLR")
            F.beam(sn, (cx + s * ww * .26, .05, 2.3), (cx + s * ww * .23, .05, 3.35), .2, .2)
        F.door(Op(W * .16, 1.15, .12, 2.3), gr, .2, glazed=.45, light=.3)
        vous(F, o, .46, [sn, "#a39b87"], .1, 15)
        for j, k in ((1, 0), (3, 0), (5, 0), (7, 0), (9, 0)):       # raised blocks round the arch
            t = math.pi * j / 10
            F.box("#c6beab", cx + (ww / 2 + .2) * math.cos(t) - .2, cx + (ww / 2 + .2) * math.cos(t) + .2, 2.3 + 1.62 * math.sin(t) - .22, 2.3 + 1.62 * math.sin(t) + .22, .2)
        F.box("#c6beab", cx - .24, cx + .24, 3.7, 4.35, .32)
        for x in (.31, .97):
            F.box(sn, W * x - .2, W * x + .2, 1.95, 2.55, .22)
            F.box(sn, W * x - .17, W * x + .17, -.5, 1.95, .06)
        F.box(sn, 0.05, W * .3, 2.6, 2.78, .4)
        F.box(sn, 0.15, W * .28, 3.0, 3.75, .06)
        for j in range(3):                                         # three small lights over the hood
            F.rect("#4a4c48", .45 + j * .55, .8 + j * .55, 3.1, 3.6, -.07)
        for s, c in ((1, .2), (-1, W * .27)):
            F.beam(sn, (c, -.2, 2.85), (W * .16, -.2, 3.2), .14, .3)
        F.box(sn, .05, W * .3, 3.75, 3.95, .22)
    F.box(sn, -.08, W + .08, 4.3, 5.0, .16, always=True)
    F.box("#a59d89", -.12, W + .12, 4.92, 5.06, .34, always=True)
    F.box("#a59d89", -.1, W + .1, 4.24, 4.34, .26)
    F.text("PRINCE OF ORANGE", W * .5, 4.62, .18, .46, "#827a66", W * .88)
    if not K.FAR:
        for j in range(18):
            F.blob(K.rng.choice(["#4d6b38", "#5f7d42", "#6d7a3a"]), W * K.rng.choice([.03, .3, .9, .97]) + K.rng.uniform(-.35, .35), -.3, 5.05 + K.rng.random() * .8, .1 + .1 * K.rng.random())
    for f in b.fr[1:]:
        f.rect(org, 0, f.W, 4.35, H)
        f.rect(gz, 0, f.W, -.6, 4.35)
    b.done("Prince of Orange, former pub")


def bend_block():
    """three storeys at the bend: brown stock with white bands, red arched heads, two white shopfronts"""
    br, rd, wh = ST("#8b6f4b"), "#9c4a30", "#eceae3"
    H = 9.5
    b = B(92, H, br, D=40, fe=[(-569.5, 693.1), (-564, 693.5), (-557.6, 694)], cuts=(.5,), rear=8.0)
    for j, F in enumerate(b.fr):
        W = F.W
        kw = dict(arch="seg", rise=.14, nx=1, nz=1, stripe=[rd, "#8a3f29"], sw=.24, sill=wh)
        facade(F, br, H, [R(4.25, 1.75, xs=[.3, .72] if j == 0 else [.28, .72], w=1.2, **kw), R(7.35, 1.4, xs=[.27, .73], w=1.1, **kw)], zb=3.4,
               bands=[(3.8, .16, wh, .05), (6.55, .55, wh, .05), (6.42, .13, rd, .07), (9.05, .1, rd, .05)])
        coping(F, 0, W, H, "#8a4430", .1, .06)
        F.dentils(rd, 0, W, 9.2, .07, .16, .12, .3)
        if j == 0:
            shop(F, 3.75, wh, "#f0efe9", [("w", 1.0), ("w", 1.0), ("d", 1.0), ("w", 1.3), ("d", 1.1)], "NAIL STUDIO", "#2f4a9a", trim="#f2f0ea", wall=br, lights=1, mull=1, riser=.6, size=.42, fh=.7)
            F.rect("#1b1c1e", W * .8, W * .955, .04, 2.2, .08)
            F.box(wh, W * .5 - 1.0, W * .5 + 1.0, 5.15, 5.5, .04)
            F.text("HIGH STREET", W * .5, 5.33, .06, .18, "#23262b", 1.8)
        else:
            shop(F, 3.75, wh, "#f0efe9", [("w", 2.6), ("d", 1.0), ("w", 1.4)], "CHARITY SHOP", "#c03a30", trim="#4a4d50", wall=br, lights=0, mull=1, riser=.35, size=.45, fh=.85)
    ring = [tuple(q) for q in b.ring]
    for a, c in zip(ring, ring[1:] + ring[:1]):
        L = math.hypot(c[0] - a[0], c[1] - a[1])
        if L < 4 or min(a[1], c[1]) > 692.9:
            continue
        g = Frame(a, c, (-561, 681), b.y0)
        n = max(1, int(L / 5.0))
        for z in (4.25, 7.35):
            if z > 7 and L > 15:
                continue
            for j in range(n):
                pwin(g, L * (j + .5) / n, z, 1.05, 1.4, y=-.02)
    F = b.fr[1]
    F.chimney(br, F.W - .4, 4, H, H + 1.8, .8, 1.3, 4)
    b.done("brown stock block at the bend")


def brown_brick():
    """yellow-brown stock with white hoods and sills and a toothed white cornice; shutter left, door right"""
    br, wh = ST("#9a7c50"), "#e9e6dc"
    H = 10.4
    b = B(100, H, br, D=8.5, rear=8.0)
    F = b.F
    W = F.W
    facade(F, br, H, [R(4.75, 1.75, xs=[.3, .7], w=.95, nx=0, nz=1, head="hood", hcol=wh, sill=wh), R(7.95, 1.35, xs=[.3, .7], w=.95, nx=0, nz=1, head="lin", hcol=wh, sill=wh)], zb=3.4)
    for x in (.3, .7):
        F.box(wh, W * x - .55, W * x + .55, 4.1, 4.66, .06)
        F.box(wh, W * x - .55, W * x + .55, 7.35, 7.86, .06)
        for s in (-1, 1):
            F.box(wh, W * x + s * .5 - .08, W * x + s * .5 + .08, 7.0, 7.5, .16)
    F.box(wh, 0, W, 7.18, 7.34, .14)
    corn(F, 0, W, H, wh, .32)
    F.dentils(wh, 0, W, H - .42, .24, .2, .12, .27)
    facade(F, "#e6e4dc", 3.75, [R(.05, 2.45, xs=[.36], w=W * .5, kind="shut", dcol="#9a9b97"), R(.08, 2.45, xs=[.8], w=W * .17, kind="door", dcol="#6f6a60")])
    for x in (.055, .665, .945):
        F.box("#f0eee8", W * x - .22, W * x + .22, -.5, 2.75, .1)
    F.box("#efeee8", 0, W, 2.75, 3.55, .2, always=True)
    F.box("#8f9492", W * .1, W * .66, 2.88, 3.42, .22)
    F.text("SPORTS & COUNTRY", W * .38, 3.15, .24, .3, "#e9e7df", W * .5)
    F.box("#dcd9cf", -.02, W + .02, 3.55, 3.75, .32, always=True)
    b.done("yellow-brown stock, white hoods")


def stucco_corner():
    """the yellow stock corner: a three-storey front block, a one-storey white shop set at an angle in the corner, and a
    lower stock wing behind them"""
    st, red, wt, sl = ST("#ac9156"), BR("#b0603c"), RN("#e6dfcd"), SL("#474b52")
    y = ground(-1132.3, 721.4)
    H = 8.6
    b = B(1, 3.3, st, D=16, fe=[(-1135.2, 722.3), (-1129.3, 723.7)], y0=y, rear=6.0)
    F = b.F
    W = F.W
    e, q = blk(F, st, 0, W, 0, 13.0, 3.2, H, cap=None)
    K.roof(sl, st, q, y + H, 2.2, "hip")
    c, q2 = blk(F, st, W, 10.7, 5.3, 16.4, 3.2, 6.3, cap=None, front=True)
    K.roof(sl, st, q2, y + 6.3, 1.9, "hip")
    for x in (.3, .72):
        pwin(c, c.W * x, 4.2, .95, 1.4, y=-.02)
    K.roof(sl, None, [tuple(F.game(x, yy, 0)[k] for k in (0, 2)) for x, yy in ((.3, 16.2), (11.6, 16.2), (11.6, 27.6), (.9, 27.6))], y + 6.0, 1.9, "hip")
    hd = dict(head="lin", hcol="#e6dfcd")
    facade(F, st, H, [R(4.25, 1.75, xs=[.33, .68], w=1.0, **hd), R(6.75, 1.3, xs=[.33, .68], w=1.0, **hd)], zb=3.2, bands=[(6.25, .1, red), (8.2, .14, red)])
    for x0, x1 in ((0, .42), (W - .42, W)):
        F.rect(red, x0, x1, 3.4, H, -.012)
    F.box("#8c4a30", 0, W, H - .1, H + .06, .14, .1, "FKLRTB", always=True)
    facade(F, wt, 3.4, [R(.7, 1.9, xs=[.36], w=2.6, nx=1, nz=0, sill="#efe9da", lit=True), R(.05, 2.4, xs=[.82], w=1.0, kind="door", dcol="#5b6a78", light=.35)])
    for x in (.04, .68, .96):
        F.box("#efe9da", W * x - .16, W * x + .16, -.5, 3.1, .12)
    F.box("#efe9da", 0, W, 3.1, 3.45, .22, always=True)
    # the angled shop: from the front block's corner back to the wing
    g = lambda x, yy: tuple(F.game(x, yy, 0)[k] for k in (0, 2))
    A, C, D_, E = g(W, .25), g(10.6, 3.6), g(10.6, 5.4), g(W, 5.4)
    K.body(wt, [A, C, D_, E], y - 1.5, y + 3.3, skip=[(A, C)], cap="s2_flat")
    if not K.FAR:
        SOLID.append(["ring", [A, C, D_, E], y - 1.5, y + 3.3])
    f = Frame(A, C, g(W + 1, 5), y)
    w = f.W
    facade(f, wt, 3.3, [R(.75, 1.75, xs=[.3], w=1.7, nx=2, nz=1, sill="#efe9da", lit=True), R(.05, 2.4, xs=[.76], w=1.05, kind="door", dcol="#5f7488", glazed=.7)])
    f.box("#c8506a", .1, w - .05, 2.65, 3.4, .24, 0, "FLRTB", always=True)
    f.text("PIZZA KITCHEN", w * .5, 3.03, .26, .36, "#f4ece2", w * .7)
    for x in (.03, .56, .97):
        f.box("#efe9da", w * x - .12, w * x + .12, -.5, 2.65, .08)
    # stucco goes on round the ground storey of the drive side; the parade side is a blank painted wall
    for a, d in (((-1141, 726.3), (-1143.7, 737.2)),):
        s = Frame(off_lane(a), off_lane(d), (-1136, 735), y)
        s.rect(wt, 0, s.W, -1, 2.9, -.02)
        for x in (.25, .6):
            pwin(s, s.W * x, 4.0, .95, 1.4, y=-.02)
    fl = Frame(g(0, 0), g(0, 13.0), g(3, 5), y)
    fl.rect(RN("#c9b18a"), 0, fl.W, -1.5, H - .1, -.03)
    F.chimney(st, W * .75, 9.0, H + .8, H + 3.6, .8, 1.1, 4)
    F.chimney(st, 9.9, 9.5, 6.6, 9.2, .7, .9, 3)
    b.done("yellow stock corner over a stucco shop")
    # railings of the gated car park beside it
    rail_run([(-1128.6, 724.6), (-1122.5, 726.4), (-1116.5, 728.0), (-1113.2, 728.9)], 1.5, wall=BR("#7a4d3f"), wh=.45)


def cupola_house():
    """cream stone centre between brown brick sides: a tall glazed arch and two side lights, a dormer and a small cupola"""
    br, st = BR("#7b5240"), RN("#e2d6b8")
    sc, wh = "#e2d6b8", "#f2f0ea"
    H = 9.3
    b = B(120, H, br, D=9, rear=7.5, roof=("mansard", 2.7, "#36404f", 0))
    F = b.F
    W = F.W
    a, c = W * .2, W * .8
    for x0, x1 in ((0, a), (c, W)):                # brick only at the sides: the stone centre has its own openings
        facade(F, br, H, [], x0, x1, zb=3.6)
        F.rect(br, x0, x1, 3.0, 3.8)
    m, s = W / 2, W * .205
    big = Op(m, 1.35, 4.3, 3.15, "round")
    sides = [Op(m - s, .5, 4.45, 2.75), Op(m + s, .5, 4.45, 2.75)]
    F.wall(st, a, c, 3.6, H, [big] + sides, t=.18)
    if not K.FAR:
        for o in [big] + sides:
            F.pane(("rc_glass", "#ffb060" if o is big else "#000000"), o, .18)
            F.rect("#7f93a0", o.x0, o.x1, o.z0, o.z1, .175)          # sky in the panes: the real ones read pale
        for o, nx, nz in ((big, 3, 6), (sides[0], 1, 6), (sides[1], 1, 6)):
            F.frame(o, wh, .18, .09, .08)
            F.bars(o, wh, .18, nx, nz, .05, .06)
        F.box(wh, big.x0, big.x1, 5.85, 6.2, .06, .18, "FTB")       # the panel between the two tiers
        F.box(wh, m - .05, m + .05, 4.3, big.top - .05, -.08, .18, "FLR")
        F.arch_band(sc, big, .2, .12, foot=False)
        F.box(sc, m - .16, m + .16, big.top - .02, big.top + .5, .2)
        for j in range(9):                                          # the small stone balustrade under the arch
            F.cyl(sc, m - .72 + .18 * j, -.2, 3.85, 4.15, .055, n=6, cap=False)
        F.box(sc, m - .85, m + .85, 4.15, 4.28, .3)
        F.box(sc, m - .85, m + .85, 3.75, 3.86, .3)
        for sg in (-1, 1):                                          # curling stone at the arch's shoulders
            x = m + sg * W * .24
            F.disc(sc, x, 8.05, .26, .26, .16, 10, .14)
            F.disc("#c9bd9d", x, 8.05, .12, .12, .18, 8, .02)
            F.box(sc, x - .5, x + .5, 7.45, 7.6, .14)
            pwin(F, m + sg * W * .39, 7.75, .42, .55, wh, nx=1, nz=1)
    for x in (m - W * .125, m + W * .125, a + .1, c - .1):
        F.box(sc, x - .1, x + .1, 4.2, 7.5, .16, always=True)
    F.quoins(sc, 0, 3.9, H - .5, 1)
    F.quoins(sc, W, 3.9, H - .5, -1)
    corn(F, 0, W, H, sc, .35, True)
    # cream stone ground storey: a wide fan arch between two small arched doorways
    facade(F, st, 3.75, [R(.7, 1.15, xs=[.5], w=2.6, arch="round", nx=0, nz=0, col=wh, sill=sc, lit=True), R(.08, 2.1, xs=[.115], w=.8, arch="round", kind="door", dcol="#c08a5c", glazed=.0), R(.08, 2.1, xs=[.885], w=.8, arch="round", kind="door", dcol="#5a4030", glazed=.55)], y=-.12)
    F.box("#efe6cd", W * .16, W * .84, 3.3, 3.72, .2)
    F.box(sc, 0, W, 3.75, 3.9, .3, always=True)
    if not K.FAR:
        for j in range(9):
            t = math.pi * j / 8
            F.beam(wh, (m + .3 * math.cos(t), -.03, 1.85 + .3 * math.sin(t)), (m + 1.28 * math.cos(t), -.03, 1.85 + 1.28 * math.sin(t)), .05)
        for x in (-.62, 0, .62):
            F.box(wh, m + x - .03, m + x + .03, .7, 1.85, .03, .0, "FLR")
    F.text("BATHS & TILES", m, 3.5, .22, .22, "#8a7a58", W * .55)
    # dormer, cupola with its weathervane, chimney
    F.box(wh, m - .95, m + .95, H + .06, H + 1.75, -.12, 1.8, "FLRT", always=True)
    F.box("#36404f", m - 1.05, m + 1.05, H + 1.75, H + 1.87, .0, 1.8, "FLRTB", always=True)
    for x in (-.58, 0, .58):
        pwin(F, m + x, H + .35, .52, 1.2, wh, nx=0, nz=2, y=.12)
    x, y0, z = W * .8, 1.7, H + 2.0
    F.cyl("#36404f", x, y0, z - .6, z + .3, .85, .75, 8, always=True)
    F.cyl(wh, x, y0, z + .3, z + .45, .72, .72, 8, always=True)
    F.cyl(("rc_glass", "#ffb060"), x, y0, z + .45, z + 1.25, .54, .54, 8, always=True)
    for j in range(8):
        t = math.pi * j / 4
        F.cyl(wh, x + .56 * math.cos(t), y0 + .56 * math.sin(t), z + .45, z + 1.25, .07, n=5, cap=False)
    F.cyl(wh, x, y0, z + 1.22, z + 1.36, .74, .74, 8, always=True)
    F.cyl("#36404f", x, y0, z + 1.36, z + 1.7, .72, .5, 8, cap=False, always=True)
    F.cyl("#36404f", x, y0, z + 1.7, z + 1.95, .5, .08, 8, always=True)
    F.cyl(IRON, x, y0, z + 1.95, z + 2.95, .03, n=5)
    if not K.FAR:
        F.beam(IRON, (x - .35, y0, z + 2.5), (x + .35, y0, z + 2.5), .04)
        F.beam(IRON, (x - .25, y0, z + 2.8), (x + .3, y0, z + 2.8), .12, .03)
    F.chimney(br, W * .07, 3.0, H + .4, H + 3.0, .8, 1.2, 3)
    b.done("cream stone centre, cupola")


def bez(a, c, b, n):
    """n + 1 points on the curve from a to b that leaves and arrives along the lines to c"""
    return [tuple((1 - t) ** 2 * a[i] + 2 * t * (1 - t) * c[i] + t * t * b[i] for i in range(2)) for t in [j / n for j in range(n + 1)]]


def red_corner():
    """dark red brick, its corner rounded: an arched window below, a bowed cream bay over it, a cream roundel at the top"""
    red, cr, dk = BR("#9a4e38"), "#e3dcc8", "#8a442f"
    H = 11.6
    b = B(155, H, red, D=26, rear=8.0, cuts=(.27,), fe=[(-804.9, 754.7), (-797.6, 752.9), (-795.6, 754.8)])
    F = max(b.fr, key=lambda f: f.W)
    c = min(b.fr, key=lambda f: f.W)
    W = F.W
    key = dict(head="sur", hcol=cr, sill=cr)
    facade(F, red, H, [R(5.0, 1.45, xs=[.33, .74], w=1.0, arch="round", nx=0, head="arch", hcol="#7d3d2c", sill=cr), R(8.4, 1.5, xs=[.33, .74], w=1.0, nx=0, sill=cr, head="lin", hcol=cr),
                       R(2.3, 1.9, xs=[.44], w=2.3, nx=0, nz=0, mull=(.33, .67), **key), R(.55, 1.25, xs=[.44], w=2.3, nx=0, nz=0, mull=(.33, .67), **key),
                       R(.5, 2.2, xs=[.91], w=.85, kind="door", dcol="#1e1f21", light=.0, head="lin", hcol=cr)], bands=[(4.55, .12, dk, .05), (7.6, .16, dk, .06)])
    corn(F, 0, W, H, cr, .3)
    # the rounded corner: from the front's end round to the side street's wall
    P = c.game(0, 0, 0)
    Q = c.game(c.W, 0, 0)
    P, Q = (P[0], P[2]), (Q[0], Q[2])                               # P is the side street's end, Q the front's
    n = 8 if not K.FAR else 4
    pts = bez(P, (-796.07, 752.52), Q, n)
    ins = (-798.5, 757.0)
    for p, q in zip(pts, pts[1:]):
        f = Frame(p, q, ins, b.y0)
        f.rect(red, 0, f.W, -2.0, H + .55)
        f.rect(red, f.W, 0, H, H + .55, .3)
        for z, h, o_, m in ((4.35, .14, .05, dk), (7.75, .14, .05, dk), (H - .3, .16, .12, cr), (H - .14, .2, .24, cr), (H + .55, .12, .08, cr)):
            f.box(m, -.02, f.W + .02, z, z + h, o_, 0 if z < H else .3, "FTB", always=z > H - 1)
    K.face("s2_flat", [K.wpt(*p, b.y0 + H + .1) for p in K._ccw(pts)])
    if not K.FAR:
        SOLID.append(["ring", pts, b.y0 - 1, b.y0 + H])
    x, y0 = c.W / 2, -.71                                            # the face of the curve in the chamfer's measure
    # ground: an arched cream window under a moulded brick arch
    o = Op(x, 1.05, 1.75, 1.0, "round")
    F_ = c
    if K.FAR:
        F_.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.top, y0 - .08)
    else:
        F_.pane(("rc_glass", "#ffb060"), o, y0 - .06)
        F_.frame(o, cr, y0 - .06, .1, .05)
        F_.bars(o, cr, y0 - .06, 2, 2)
        F_.arch_band(cr, o, .18, .12, y=y0, foot=False)
        F_.arch_band(dk, Op(x, 1.45, 1.75, 1.0, "round"), .2, .16, y=y0 + .08, foot=False)
        for s in (-1, 1):
            F_.box(cr, x + s * .62 - .1, x + s * .62 + .1, 1.7, 2.75, .12 - y0, y0 + .3, "FLR")
        F_.box(cr, x - .85, x + .85, 1.58, 1.73, .16 - y0, y0 + .3)
        F_.box(cr, x - .95, x + .95, 2.7, 2.86, .1 - y0, y0 + .3)
        F_.box(cr, x - .13, x + .13, 3.2, 4.0, .3 - y0, y0)
    # first floor: the bowed bay on its corbel
    cy, r, m = -.1, 1.22, 14
    c.cyl(cr, x, cy, 3.95, 4.55, .4, r + .05, m, cap=False, always=True)
    c.cyl(cr, x, cy, 4.55, 5.35, r, r, m, cap=False, always=True)
    c.cyl(cr, x, cy, 5.35, 5.45, r + .06, r + .06, m, always=True)
    c.cyl(cr, x, cy, 5.45, 7.15, r - .06, r - .06, m, cap=False, always=True)
    c.cyl(cr, x, cy, 7.15, 7.5, r + .02, r + .1, m, always=True)
    c.cyl("#cfc5ad", x, cy, 7.5, 7.72, r + .1, .5, m, always=True)
    for a0, a1 in ((-2.03, -1.11), (-1.0, -.42), (-2.72, -2.14)):    # a broad light to the front and one each side
        q = [a0 + (a1 - a0) * j / 3 for j in range(4)]
        for s, t in zip(q, q[1:]):
            u, v = [(x + (r - .02) * math.cos(k), cy + (r - .02) * math.sin(k)) for k in (s, t)]
            c.f(("rc_glass", "#ffb060" if a0 < -1.5 else "#000000"), [(u[0], u[1], 5.55), (v[0], v[1], 5.55), (v[0], v[1], 7.02), (u[0], u[1], 7.02)])
            if not K.FAR:
                c.beam("#f2f0ea", (u[0], u[1], 6.3), (v[0], v[1], 6.3), .05)
        if not K.FAR:
            for k in (a0, a1, (a0 + a1) / 2):
                g = (x + (r + .01) * math.cos(k), cy + (r + .01) * math.sin(k))
                c.beam("#f2f0ea", (g[0], g[1], 5.5), (g[0], g[1], 7.08), .06)
    # second floor: the roundel with its scrolls, and the date stone in the parapet
    if not K.FAR:
        c.disc(cr, x, 9.55, .85, .72, -y0 + .13, 18, .2)
        c.disc("#cfc5ad", x, 9.55, .62, .55, -y0 + .15, 16, .03)
        c.disc(cr, x, 9.55, .55, .49, -y0 + .16, 16, .03)
        for s in (-1, 1):
            c.disc(cr, x + s * .85, 9.35, .2, .2, -y0 + .05, 8, .3)
        c.box(cr, x - .2, x + .2, 10.15, 10.4, -y0 + .16, y0 + .1)
        c.box(cr, x - .45, x + .45, H + .1, H + .48, -y0 + .05, y0 + .1)
        c.text("1859", x, H + .29, -y0 + .07, .24, "#4a4238", .7)
    flank(b, "L", red, rows=[R(5.0, 1.5, 4, 1.0, nx=0, arch="round", head="arch", hcol="#7d3d2c"), R(8.4, 1.4, 4, 1.0, nx=0), R(1.2, 1.7, 4, 1.0, nx=0, arch="round")], base=(RN("#e6e2d8"), .7))
    b.done("dark red brick, rounded corner")


def corner_unit(F, H, wall, cream, dark):
    """the arcade's east end: a round brick turret with cream windows on the corner, a plain bay beside it"""
    W = F.W
    facade(F, wall, H, [R(5.0, 1.95, xs=[.66], w=2.1, nx=1, nz=0, col=cream, sill=cream, head="lin", hcol=cream), R(8.6, 1.5, xs=[.66], w=1.6, nx=0, nz=1, col=cream, sill=cream, head="lin", hcol=cream)], zb=3.9,
           bands=[(7.75, .2, cream, .08), (9.0, .12, cream), (9.6, .12, cream), (10.4, .16, cream, .05), (11.2, .12, cream)])
    corn(F, 0, W, H, wall, .2)
    x, y, r, n = .2, 1.25, 1.5, 10
    F.cyl(wall, x, y, 4.0, H + .5, r, r, n, always=True)
    for z, h, o in ((4.55, .2, .08), (7.35, .25, .1), (8.0, .2, .12), (10.3, .2, .08), (H - .3, .25, .16), (H + .4, .16, .1)):
        F.cyl(cream, x, y, z, z + h, r + o, r + o, n, always=h > .22)
    for z0, z1 in ((5.0, 7.1), (8.4, 10.1)):
        for a in (-2.45, -1.75, -1.05, -.35):
            q = [(x + (r + .02) * math.cos(a + s * .28), y + (r + .02) * math.sin(a + s * .28)) for s in (-1, 0, 1)]
            for u, v in zip(q, q[1:]):
                F.f(("rc_glass", "#ffb060" if a < -1.5 else "#000000"), [(*u, z0), (*v, z0), (*v, z1), (*u, z1)])
            if not K.FAR:
                at = lambda k: (x + (r + .05) * math.cos(k), y + (r + .05) * math.sin(k))
                for k in (a - .28, a + .28):
                    F.f(cream, [(*at(k - .045), z0 - .05), (*at(k + .045), z0 - .05), (*at(k + .045), z1 + .05), (*at(k - .045), z1 + .05)])
                for zz in (z0, (z0 + z1) / 2, z1):
                    for k in (a - .28, a):
                        F.f(cream, [(*at(k), zz - .05), (*at(k + .28), zz - .05), (*at(k + .28), zz + .05), (*at(k), zz + .05)])
    F.cyl(dark, x, y, -.8, .75, r + .1, r + .1, n, cap=False, always=True)
    F.cyl(("rc_glass", "#ffb060"), x, y, .75, 2.75, r, r, n, cap=False, always=True)
    F.cyl(dark, x, y, 2.75, 4.0, r + .12, r + .16, n, always=True)
    F.cyl("#26282b", x, y, 3.9, 4.12, r + .4, r + .4, n, always=True)
    if not K.FAR:
        for a in (-2.8, -2.1, -.7, .0):
            F.beam(dark, (x + (r + .04) * math.cos(a), y + (r + .04) * math.sin(a), .7), (x + (r + .04) * math.cos(a), y + (r + .04) * math.sin(a), 2.8), .22)
        F.blob(cream, x, y, H + .95, .28)
        SOLID.append(["ring", [tuple(F.game(x + r * math.cos(math.pi * j / 5), y + r * math.sin(math.pi * j / 5), 0)[k] for k in (0, 2)) for j in range(10)], F.y0 - 1, F.y0 + H])


GROUPS = {
    "n1": (-1127.0, 690.0, lambda: (flats_n1(), terrace_a())),
    "n2": (-1062.0, 715.0, lambda: (foreland(), blue_white(), pink_row(), deco(), bow_shops())),
    "n3": (-990.0, 735.0, lambda: (ship_inn(), chatham_house(), canopy_shop(), aqua_office(), central_wharf())),
    "n4": (-910.0, 745.0, lambda: (wharf_row(), almshouses())),
    "n5": (-815.0, 740.0, lambda: (store60(), prince(), n_113_116())),
    "n6": (-737.0, 672.0, lambda: (slab(),)),
    "n7": (-670.0, 700.0, lambda: (white_n(), corner80s())),
    "n8": (-598.0, 685.0, lambda: (bank(), ne_rest())),
    "s1": (-1120.0, 728.0, lambda: (church_centre(), stucco_corner(), brick_grocer(), corner_offlicence())),
    "s2": (-1065.0, 742.0, lambda: (parade_b(),)),
    "s3": (-1000.0, 755.0, lambda: (synagogue(), dentist(), pigeon())),
    "s4": (-930.0, 762.0, lambda: (striped_c(), sombrero(), chapel())),
    "s5": (-860.0, 763.0, lambda: (orchid(), lime(), grey_pair_and_gable(), s_167_168(), sooty_twins())),
    "s6": (-790.0, 755.0, lambda: (s_151_155(), s_156_158())),
    "s7": (-728.0, 738.0, lambda: (south_row_1(), south_row_2())),
    "s8": (-672.0, 722.0, lambda: (south_row_3(), kerak(), cupola_house(), house_135())),
    "s9": (-610.0, 708.0, lambda: (striped_gables(), arcade())),
    "p1": (-1080.0, 728.0, lambda: (paving(PAVE_W, -1000.0), props_w())),
    "p2": (-900.0, 755.0, lambda: (paving(-1000.0, -780.0), yard(-882, -834, 741, 752))),
    "p3": (-680.0, 715.0, lambda: (paving(-780.0, PAVE_E), props_e())),
}


def run():
    want = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if a]
    models = os.path.join(ROOT, "assets", "models")
    jp = os.path.join(HERE, "sv_banks2.json")
    data = json.load(open(jp)) if want and os.path.exists(jp) else {}
    solid, skips = data.get("_solid", {}), data.get("_skip", {})
    log = []
    if not want or any(w[0] == "p" for w in want):           # a plain pass first: the paving runs up to the fronts
        K.FAR = True
        for name, (ox, oz, fn) in GROUPS.items():
            if name[0] != "p":
                K.reset((ox, oz))
                SHADE[:] = [.88, .95, .97] if name[0] == "n" else [1.03, 1.2, 1.12]
                try:
                    fn()
                except Exception:
                    log.append("PLAIN PASS FAILED " + name)
    for name, (ox, oz, fn) in GROUPS.items():
        if want and name not in want:
            continue
        for far in (False, True):
            K.FAR = far
            K.REAR = None
            SHADE[:] = [.88, .95, .97] if name[0] == "n" else [1.03, 1.2, 1.12]
            K.reset((ox, oz))
            if not far:
                SOLID.clear()
                SKIPPED.clear()
            try:
                fn()
            except Exception:
                log.append("FAILED " + name + "\n" + traceback.format_exc())
                break
            log.append(K.export(os.path.join(models, "s2_%s%s.glb" % (name, "_far" if far else "")), "s2_%s%s" % (name, "_far" if far else "")))
            if not far:
                data[name] = {"origin": [ox, oz], "signs": list(map(list, K.SIGNS)), "lamps": list(map(list, K.LAMPS))}
                solid[name] = json.loads(json.dumps(SOLID))
                skips[name] = [list(p) for p in SKIPPED]
                log += ["   %s: %d" % tuple(c) for c in K.COUNT]
    data["_solid"], data["_skip"] = solid, skips
    json.dump(data, open(jp, "w", newline="\n"))
    K.FAR = False                                            # one plain collision mesh, about (-900, 720)
    K.reset((-900.0, 720.0))
    for name in GROUPS:
        for s in solid.get(name, []):
            if s[0] == "ring":
                r, y0, y1 = s[1], s[2], s[3]
                for a, b in zip(r, r[1:] + r[:1]):
                    K.face("s2_solid", [K.wpt(*a, y0), K.wpt(*b, y0), K.wpt(*b, y1), K.wpt(*a, y1)])
                K.face("s2_solid", [K.wpt(*p, y1) for p in r])
            elif s[0] == "wall":
                a, b, y0, y1 = s[1:]
                K.face("s2_solid", [K.wpt(*a, y0), K.wpt(*b, y0), K.wpt(*b, y1), K.wpt(*a, y1)])
            else:
                K.face("s2_solid", [K.wpt(p[0], p[2], p[1]) for p in s[1]])
    log.append(K.export(os.path.join(models, "s2_solid.glb"), "s2_solid"))
    return log


try:
    out = run()
except Exception:
    out = [traceback.format_exc()]
open(os.path.join(HERE, "sv_banks2.log.tmp"), "w").write("\n".join(out))
os.replace(os.path.join(HERE, "sv_banks2.log.tmp"), os.path.join(HERE, "sv_banks2.log"))
