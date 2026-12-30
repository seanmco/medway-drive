# Isle of Grain outside the village: the works beside the A228 / B2001 (level crossing, port junction, gas terminal,
# power station, CHP, converter halls, port sheds) as models on the mapped outlines and measured heights.
#
# Plain Python, no Blender needed:   python -I tools/blender/lm_sv_grain_works.py
# Reads  data/tiles, data/terrain.   Writes assets/models/lm_sv_grain_works_*.glb (near and _far) and the tables of
# scripts/lm_sv_grain_works.gd (from lm_sv_grain_works.gd.in), and prints triangle counts and clearance checks.
#
# Axes are the game's own (x east, y up, z south); every model is placed at (origin x, 0, origin z), heights are
# metres above datum. Colours sit in the vertices; material names are the keys the script registers.
import json, math, os, struct, gzip, random, sys
import array

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
TILES = os.path.join(ROOT, "data", "tiles")
MODELS = os.path.join(ROOT, "assets", "models")
P = "lm_sv_grain_works"

# ------------------------------------------------------------------------------------------------ map data

feats = []
for i in range(9, 14):
    for j in range(-9, -3):
        f = os.path.join(TILES, "t_%d_%d.json" % (i, j))
        if os.path.exists(f):
            for e in json.load(open(f, encoding="utf8")):
                feats.append(("%d_%d" % (i, j), e))

ROADW = {"primary": 11.0, "secondary": 7.8, "tertiary": 8.5, "unclassified": 6.5, "residential": 6.5, "service": 4.0, "track": 3.2, "living_street": 5.5}
ways = []        # (kind, half width, points, tags)
trees = []
blds = []
for key, e in feats:
    g = e["t"]
    if "_trees" in g:
        t = e["tr"]
        trees += [(t[k] / 10, t[k + 1] / 10, t[k + 2] / 10, t[k + 3] / 10) for k in range(0, len(t) - 3, 4)]
        continue
    pts = [(e["p"][k] / 10, e["p"][k + 1] / 10) for k in range(0, len(e["p"]), 2)]
    if "building" in g:
        blds.append((key, g, pts[:-1] if pts[0] == pts[-1] else pts))
    elif g.get("highway") in ROADW and g.get("area") != "yes":
        ways.append(("road", ROADW[g["highway"]] / 2, pts, g))
    elif "highway" in g:
        ways.append(("foot", 0.9, pts, g))
    elif "railway" in g:
        ways.append(("rail", 1.8, pts, g))

_h = {}
def ground(x, z):
    i, j = math.floor(x / 1000), math.floor(z / 1000)
    if (i, j) not in _h:
        f = os.path.join(ROOT, "data", "terrain", "h_%d_%d.bin" % (i, j))
        a = array.array("h")
        a.frombytes(gzip.open(f).read())
        _h[(i, j)] = a
    h = _h[(i, j)]
    fx, fz = (x - i * 1000) / 5, (z - j * 1000) / 5
    a, b = min(199, int(fx)), min(199, int(fz))
    tx, tz = fx - a, fz - b
    k = b * 201 + a
    return 0.1 * ((h[k] * (1 - tx) + h[k + 1] * tx) * (1 - tz) + (h[k + 201] * (1 - tx) + h[k + 202] * tx) * tz)

def segd(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    l = dx * dx + dz * dz
    t = 0 if l == 0 else max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / l))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dz)

_grid = {}
def _cells():
    for k, w, q, g in ways:
        for a, b in zip(q, q[1:]):
            for i in range(int(min(a[0], b[0]) // 40) - 1, int(max(a[0], b[0]) // 40) + 2):
                for j in range(int(min(a[1], b[1]) // 40) - 1, int(max(a[1], b[1]) // 40) + 2):
                    _grid.setdefault((i, j), []).append((k, w, a, b))

def clear(p, kinds=("road", "rail", "foot")):
    """Metres from a point to the nearest edge of each kind of way, up to 40 m away."""
    if not _grid:
        _cells()
    out = {k: 999.0 for k in kinds}
    for k, w, a, b in _grid.get((int(p[0] // 40), int(p[1] // 40)), ()):
        if k in out:
            out[k] = min(out[k], segd(p, a, b) - w)
    return out

def inside(p, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c

def area(r):
    return sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) / 2

# ------------------------------------------------------------------------------------------------ meshes

def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

class Mesh:
    """Triangles by material: near and far are written from the same calls; `far=False` leaves a part out of the far one."""
    def __init__(s, name, ox, oz):
        s.name, s.o = name, (ox, oz)
        s.near, s.far = {}, {}
    def face(s, mat, col, pts, far=True, n=None):
        if n is None:
            ux, uy, uz = [pts[1][k] - pts[0][k] for k in range(3)]
            vx, vy, vz = [pts[-1][k] - pts[0][k] for k in range(3)]
            n = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
            l = math.sqrt(sum(q * q for q in n))
            if l < 1e-9:
                return
            n = tuple(q / l for q in n)
        for st, m in ((s.near, mat), (s.far, mat if mat in ("lit", "crane", "fence") else "paint")) if far else ((s.near, mat),):
            v = st.setdefault(m, ([], []))
            b = len(v[0])
            c = rgb(col)
            v[0].extend((q[0] - s.o[0], q[1], q[2] - s.o[1], n[i] if isinstance(n, list) else n, c) for i, q in enumerate(pts))
            for k in range(1, len(pts) - 1):
                v[1].extend((b, b + k, b + k + 1))
    def tris(s, far=False):
        return sum(len(v[1]) // 3 for v in (s.far if far else s.near).values())
    def write(s, far=False):
        st = s.far if far else s.near
        name = s.name + ("_far" if far else "")
        blob, views, acc, prims, mats = b"", [], [], [], []
        def add(b, target, **a):
            nonlocal blob
            while len(blob) % 4:
                blob += b"\0"
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(b), target=target))
            acc.append(dict(bufferView=len(views) - 1, **a))
            blob += b
            return len(acc) - 1
        for m, (vs, ix) in st.items():
            if not ix:
                continue
            ps = [v[:3] for v in vs]
            lo, hi = [min(p[k] for p in ps) for k in range(3)], [max(p[k] for p in ps) for k in range(3)]
            fl = lambda x: struct.unpack("f", struct.pack("f", x))[0]
            a0 = add(b"".join(struct.pack("<3f", *p) for p in ps), 34962, componentType=5126, count=len(ps), type="VEC3", min=[fl(q) for q in lo], max=[fl(q) for q in hi])
            a1 = add(b"".join(struct.pack("<3f", *v[3]) for v in vs), 34962, componentType=5126, count=len(ps), type="VEC3")
            a2 = add(b"".join(struct.pack("<4B", *v[4], 255) for v in vs), 34962, componentType=5121, normalized=True, count=len(ps), type="VEC4")
            a3 = add(struct.pack("<%dI" % len(ix), *ix), 34963, componentType=5125, count=len(ix), type="SCALAR")
            mats.append(dict(name=P + "_" + m, doubleSided=False))
            prims.append(dict(attributes=dict(POSITION=a0, NORMAL=a1, COLOR_0=a2), indices=a3, material=len(mats) - 1))
        while len(blob) % 4:
            blob += b"\0"
        js = json.dumps(dict(asset=dict(version="2.0", generator=P + ".py"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)],
            meshes=[dict(name=name, primitives=prims)], materials=mats, bufferViews=views, accessors=acc, buffers=[dict(byteLength=len(blob))]), separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + blob)

    # ---- solids. A plan frame is (centre x, z, unit along u); v is u turned towards +90 degrees in (x, z)
    def box(s, mat, col, c, u, su, sv, y0, y1, far=True, top=True, bottom=False, topcol=None, topmat=None, sides=True):
        v = (-u[1], u[0])
        q = [(c[0] + u[0] * a * su / 2 + v[0] * b * sv / 2, c[1] + u[1] * a * su / 2 + v[1] * b * sv / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s.prism(mat, col, q, y0, y1, far, top, bottom, topcol, topmat, sides)
    def prism(s, mat, col, q, y0, y1, far=True, top=True, bottom=False, topcol=None, topmat=None, sides=True):
        if area(q) < 0:
            q = q[::-1]
        n = len(q)                      # q runs clockwise as drawn with z down: positive area here
        if sides:
            for i in range(n):
                a, b = q[i], q[(i + 1) % n]
                s.face(mat, col, [(b[0], y0, b[1]), (a[0], y0, a[1]), (a[0], y1, a[1]), (b[0], y1, b[1])], far)
        if top:
            for t in tri(q):
                s.face(topmat or mat, topcol or col, [(p[0], y1, p[1]) for p in t[::-1]], far)
        if bottom:
            for t in tri(q):
                s.face(mat, col, [(p[0], y0, p[1]) for p in t], far)
    def cyl(s, mat, col, c, y0, y1, r0, r1=None, n=12, far=True, top=True, farn=None):
        r1 = r0 if r1 is None else r1
        p = [(math.cos(math.tau * i / n), math.sin(math.tau * i / n)) for i in range(n)]
        for i in range(n):
            a, b = p[i], p[(i + 1) % n]
            s.face(mat, col, [(c[0] + b[0] * r0, y0, c[1] + b[1] * r0), (c[0] + a[0] * r0, y0, c[1] + a[1] * r0),
                              (c[0] + a[0] * r1, y1, c[1] + a[1] * r1), (c[0] + b[0] * r1, y1, c[1] + b[1] * r1)], far)
        if top and r1 > 0:
            s.face(mat, col, [(c[0] + q[0] * r1, y1, c[1] + q[1] * r1) for q in p[::-1]], far, n=(0, 1, 0))
    def beam(s, mat, col, a, b, w, far=False):
        """A straight square member between two 3D points."""
        d = [b[k] - a[k] for k in range(3)]
        l = math.sqrt(sum(q * q for q in d))
        d = [q / l for q in d]
        x = (d[2], 0, -d[0]) if abs(d[1]) < 0.99 else (1, 0, 0)
        m = math.sqrt(sum(q * q for q in x))
        x = [q / m for q in x]
        y = (d[1] * x[2] - d[2] * x[1], d[2] * x[0] - d[0] * x[2], d[0] * x[1] - d[1] * x[0])
        k = [[(x[i] * p + y[i] * q) * w / 2 for i in range(3)] for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            e, f = k[i], k[(i + 1) % 4]
            s.face(mat, col, [tuple(a[t] + e[t] for t in range(3)), tuple(a[t] + f[t] for t in range(3)), tuple(b[t] + f[t] for t in range(3)), tuple(b[t] + e[t] for t in range(3))], far)
        s.face(mat, col, [tuple(b[t] + e[t] for t in range(3)) for e in k], far)
        s.face(mat, col, [tuple(a[t] + e[t] for t in range(3)) for e in k[::-1]], far)

def tri(r):
    """Ear clipping; r with positive area() in (x, z)."""
    r = list(r)
    out = []
    guard = 0
    while len(r) > 3 and guard < 999:
        guard += 1
        for i in range(len(r)):
            a, b, c = r[i - 1], r[i], r[(i + 1) % len(r)]
            cr = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
            if cr <= 1e-6:
                if abs(cr) <= 1e-6:
                    r.pop(i)
                    break
                continue
            if any(p not in (a, b, c) and area([a, b, p]) >= 0 and area([b, c, p]) >= 0 and area([c, a, p]) >= 0 for p in r):
                continue
            out.append((a, b, c))
            r.pop(i)
            break
    if len(r) == 3:
        out.append(tuple(r))
    return out

# ------------------------------------------------------------------------------------------------ buildings

GREYS = ["#c3c7c8", "#b1b7b9", "#d0d2ce", "#a3aaad", "#bcc1bc", "#c9c6bd"]
DARK, TRIM, DOOR, CONC, PLINTH = "#4d5357", "#7d8589", "#8b9296", "#a9a69d", "#9c988e"
ROOF = "#a4a8a8"
GREEN = "#3f7a55"

RINGS = []      # collision: [tile, bottom, top, x, z, x, z ...] as open runs of wall
REPORT = []
HEIGHTS = []    # everything at a fixed height: name, x, z, height used, ground it was set from
TRIMMED = []

class Edge:
    """A wall from a to b with the outside on its left hand seen from above in (x, z) with z down... `W` gives points on it."""
    def __init__(s, a, b, ring):
        s.L = math.dist(a, b)
        s.a, s.d = a, ((b[0] - a[0]) / s.L, (b[1] - a[1]) / s.L)
        s.n = (s.d[1], -s.d[0])                         # outward for a ring of positive area
        s.mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    def W(s, u, y, o=0.0):
        return (s.a[0] + s.d[0] * u + s.n[0] * o, y, s.a[1] + s.d[1] * u + s.n[1] * o)

def rect(m, mat, col, e, u0, u1, y0, y1, o=0.0, far=True, back=False):
    q = [e.W(u1, y0, o), e.W(u0, y0, o), e.W(u0, y1, o), e.W(u1, y1, o)]
    m.face(mat, col, q, far)
    if back:
        m.face(mat, col, q[::-1], False)

def slab(m, mat, col, e, u0, u1, y0, y1, o, far=False, o0=0.0):
    """A shallow box standing off a wall by o."""
    rect(m, mat, col, e, u0, u1, y0, y1, o, far)
    for (ua, ub) in ((u0, u0), (u1, u1)):
        q = [e.W(ua, y0, o0), e.W(ua, y0, o), e.W(ua, y1, o), e.W(ua, y1, o0)]
        m.face(mat, col, q[::-1] if ua == u0 and u0 != u1 else q, far)
    m.face(mat, col, [e.W(u1, y1, o), e.W(u0, y1, o), e.W(u0, y1, o0), e.W(u1, y1, o0)], far)

def openings(ring, hw):
    """Gaps where a mapped road or railway goes through each wall: {edge: [(u0, u1, height)]}."""
    out = {}
    n = len(ring)
    for k, w, q, g in ways:
        if k == "foot":
            continue
        for a, b in zip(q, q[1:]):
            for i in range(n):
                p0, p1 = ring[i], ring[(i + 1) % n]
                d = (b[0] - a[0]) * (p1[1] - p0[1]) - (b[1] - a[1]) * (p1[0] - p0[0])
                if abs(d) < 1e-9:
                    continue
                t = ((p0[0] - a[0]) * (p1[1] - p0[1]) - (p0[1] - a[1]) * (p1[0] - p0[0])) / d
                s = ((p0[0] - a[0]) * (b[1] - a[1]) - (p0[1] - a[1]) * (b[0] - a[0])) / d
                if -0.02 <= t <= 1.02 and -0.02 <= s <= 1.02:
                    L = math.dist(p0, p1)
                    sn = abs(d) / (L * math.dist(a, b))
                    half = (w + 1.2) / max(sn, 0.35)
                    out.setdefault(i, []).append([max(0.0, s * L - half), min(L, s * L + half)])
    for i in out:
        g = sorted(out[i])
        m = [g[0]]
        for a, b in g[1:]:
            if a <= m[-1][1] + 0.6:
                m[-1][1] = max(b, m[-1][1])
            else:
                m.append([a, b])
        out[i] = [(a, b, min(hw - 0.35, 5.4)) for a, b in m]
    return out

def trim(ring):
    """Walls that a mapped road runs along or clips are drawn in until the road is clear (never more than 3 m)."""
    n = len(ring)
    cut = openings(ring, 9.0)
    off = [0.0] * n
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        if i in cut:
            continue
        L = math.dist(a, b)
        k = max(1, int(L / 0.5))
        c = min(clear((a[0] + (b[0] - a[0]) * j / k, a[1] + (b[1] - a[1]) * j / k), ("road",))["road"] for j in range(k + 1))
        near_cut = (i - 1) % n in cut or (i + 1) % n in cut
        if c < 0.35 and not near_cut:
            off[i] = min(3.0, 0.4 - c)
    if not any(off):
        return ring
    out = []
    for i in range(n):                                      # corner i lies between walls i - 1 and i
        l = []
        for j in ((i - 1) % n, i):
            a, b = ring[j], ring[(j + 1) % n]
            L = math.dist(a, b)
            d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            l.append(((a[0] - d[1] * off[j], a[1] + d[0] * off[j]), d))
        (p, d), (q, e) = l
        x = d[0] * e[1] - d[1] * e[0]
        if abs(x) < 0.05:
            out.append(q)
            continue
        t = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / x
        out.append((p[0] + d[0] * t, p[1] + d[1] * t))
    TRIMMED.append((ring[0], [round(o, 1) for o in off]))
    return out

def front_edge(E):
    """The long wall nearest a road inside the works: doors go there."""
    big = max(e.L for e in E)
    c = [e for e in E if e.L > 0.6 * big] or E
    def d(e):
        p = (e.mid[0] + e.n[0] * 3, e.mid[1] + e.n[1] * 3)
        return min([segd(p, a, b) for k, w, q, g in ways if k == "road" for a, b in zip(q, q[1:]) if abs(a[0] - p[0]) < 160 and abs(a[1] - p[1]) < 160] or [999]) - 0.05 * e.L
    return min(c, key=d)

def shutter(m, e, u, y, w, h, col=DOOR):
    slab(m, "paint", TRIM, e, u - w / 2 - 0.2, u + w / 2 + 0.2, y, y + h + 0.35, 0.05)
    rect(m, "clad", col, e, u - w / 2, u + w / 2, y, y + h, 0.07, far=False)
    for s in (-1, 1):
        c = e.W(u + s * (w / 2 + 0.5), 0, 0.6)
        m.box("paint", "#d8b62c", (c[0], c[2]), e.d, 0.18, 0.18, y - 0.2, y + 1.0, far=False)

def pdoor(m, e, u, y, col="#5d6a72"):
    slab(m, "paint", col, e, u - 0.5, u + 0.5, y + 0.05, y + 2.1, 0.06)
    rect(m, "paint", "#33383b", e, u - 0.42, u + 0.42, y + 0.1, y + 0.24, 0.07, far=False)

def windows(m, e, y, w, h, step, u0=0.9, lit=0.3, rnd=None, frame="#e8e8e4", skip=()):
    n = max(1, int((e.L - 2 * u0 + step - w) / step))
    s = e.L / n
    for i in range(n):
        u = (i + 0.5) * s
        if any(a - w / 2 - 0.2 < u < b + w / 2 + 0.2 for a, b in skip):
            continue
        rect(m, "paint", frame, e, u - w / 2 - 0.07, u + w / 2 + 0.07, y - 0.07, y + h + 0.07, 0.025, far=False)
        rect(m, "lit" if rnd.random() < lit else "glass", "#20282e", e, u - w / 2, u + w / 2, y, y + h, 0.04, far=e.L < 80)
        rect(m, "paint", frame, e, u - 0.03, u + 0.03, y, y + h, 0.05, far=False)

def gable(m, ring, y, rise, col, far=True, over=0.35, light=True):
    """Low pitched roof on a four-cornered outline, ridge along the longer way, with roof lights and a ridge cap."""
    a, b, c, d = ring
    if math.dist(a, b) < math.dist(b, c):
        a, b, c, d = b, c, d, a
    lerp = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
    r0, r1 = lerp(a, d, 0.5), lerp(b, c, 0.5)
    def P3(p, h):
        return (p[0], h, p[1])
    out = lambda p, q, t: (p[0] + (p[0] - q[0]) / math.dist(p, q) * t, p[1] + (p[1] - q[1]) / math.dist(p, q) * t)
    half = math.dist(a, d) / 2
    dy = rise * over / half
    A, D, B, C = out(a, d, over), out(d, a, over), out(b, c, over), out(c, b, over)
    m.face("clad", col, [P3(B, y - dy), P3(A, y - dy), P3(r0, y + rise), P3(r1, y + rise)], far)
    m.face("clad", col, [P3(D, y - dy), P3(C, y - dy), P3(r1, y + rise), P3(r0, y + rise)], far)
    return a, b, c, d, r0, r1

def on_roof(a, b, c, d, y, rise, u, v, lift=0.05):
    """Point on a gable roof: u along 0..1, v across -1..1 (0 ridge)."""
    p = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
    q = (d[0] + (c[0] - d[0]) * u, d[1] + (c[1] - d[1]) * u)
    t = (v + 1) / 2
    return (p[0] + (q[0] - p[0]) * t, y + rise * (1 - abs(v)) + lift, p[1] + (q[1] - p[1]) * t)

def building(m, tile, g, ring, st):
    """One mapped building. st: style and overrides."""
    x0, z0 = ring[0]
    if area(ring) < 0:
        ring = ring[::-1]
    ring = trim(ring)
    A = area(ring)
    rnd = random.Random(int(abs(x0) * 7 + abs(z0) * 13))
    rim = sorted(ground(a[0] + (b[0] - a[0]) * k / 8, a[1] + (b[1] - a[1]) * k / 8) for a, b in zip(ring, ring[1:] + ring[:1]) for k in range(8))
    lo, hi = rim[0], rim[-1]
    gy = g0 = float(g["_g"]) / 10 if "_g" in g else rim[len(rim) // 2]
    if A < 130 and hi - gy > 0.4 and st["kind"] in ("cabin", "kiosk", "shed"):      # a small one stands on the bank, not in it
        gy = hi - 0.1
    HEIGHTS.append(("building " + st.get("what", st["kind"]), x0, z0, gy, "%s; ground round the outline %.1f to %.1f" % ("%.1f (map _g)" % g0 if "_g" in g else "%.1f (middle of the outline)" % g0, lo, hi)))
    hw = st.get("hw") or (float(g["_hw"]) / 10 if "_hw" in g else (9.0 if A > 700 else 5.0 if A > 150 else 3.0))
    hr = st.get("hr") or (float(g["_hr"]) / 10 if "_hr" in g else hw + (1.2 if A > 700 else 0.0))
    kind = st["kind"]
    n = len(ring)
    E = [Edge(ring[i], ring[(i + 1) % n], ring) for i in range(n)]
    base, top = min(lo, gy) - 0.8, gy + hw
    def dy(e, u, w=1.2):
        """Threshold of a door in wall e: the ground outside it where that is well off the one floor height."""
        q = max(ground(*e.W(min(max(u + k * w, 0), e.L), 0, 0.5)[::2]) for k in (-0.5, 0, 0.5))
        return q if abs(q - gy) > 0.2 else gy
    col = st.get("col") or GREYS[rnd.randrange(len(GREYS))]
    roof = st.get("roof") or ROOF
    gaps = openings(ring, hw)
    for i, e in enumerate(E):              # wall ends beside a gap that would still stand in the road
        k = max(1, int(e.L / 0.25))
        bad = [j * e.L / k for j in range(k + 1) if clear(e.W(j * e.L / k, 0)[::2], ("road",))["road"] < 0.3]
        if bad:
            g0 = sorted([list(q[:2]) for q in gaps.get(i, [])] + [[max(0, u - 0.3), min(e.L, u + 0.3)] for u in bad])
            j = [g0[0]]
            for a, b in g0[1:]:
                if a <= j[-1][1] + 0.6:
                    j[-1][1] = max(b, j[-1][1])
                else:
                    j.append([a, b])
            gaps[i] = [(a, b, min(hw - 0.35, 5.4)) for a, b in j]
    t0 = m.tris()
    thr = bool(gaps)
    if kind == "ruin":                     # broken walls, open to the sky
        for i, e in enumerate(E):
            k = max(2, int(e.L / 2.2))
            for j in range(k):
                h = 0.9 + rnd.random() * 1.9
                c = e.W((j + 0.5) * e.L / k, 0, -0.17)
                m.box("brick", "#7f5b4a", (c[0], c[2]), e.d, e.L / k, 0.34, base, gy + h, topcol="#8d7a66")
        for e in E:
            RINGS.append([tile, base, gy + 1.8, e.a, (e.a[0] + e.d[0] * e.L, e.a[1] + e.d[1] * e.L)])
        REPORT.append((x0, z0, kind, m.tris() - t0))
        return
    if kind == "canopy":                   # a roof on columns: the railway runs under it
        posts = []
        for i, e in enumerate(E):
            slab(m, "clad", col, e, 0, e.L, top - 0.55, top, 0.0, far=True, o0=-0.25)
            rect(m, "clad", col, e, 0, e.L, top - 0.55, top, -0.25, False)
            k = max(1, round(e.L / 8.0)) if e.L > 6 else 0
            for j in range(k + 1 if k else 0):
                c = e.W(min(max(j * e.L / k, 0.3), e.L - 0.3), 0, -0.45)
                if min(clear((c[0], c[2]), ("road", "rail")).values()) >= 1.2:
                    posts.append(((c[0], c[2]), e.d, None))
        if len(posts) < 4:                 # rails hug both edges: one row of posts between the tracks, with arms to the eaves
            e = max(E, key=lambda q: q.L)
            k = max(2, round(e.L / 9.0))
            for j in range(k + 1):
                u = 1.0 + (e.L - 2.0) * j / k
                T = [t * 0.2 for t in range(2, 150)]
                T = [t for t in T if inside(e.W(u, 0, -t)[::2], ring)]
                if not T:
                    continue
                t = max(T, key=lambda t: (min(1.2, min(clear(e.W(u, 0, -t)[::2], ("road", "rail")).values())), -abs(t - T[-1] / 2)))
                c = e.W(u, 0, -t)[::2]
                if min(clear(c, ("road", "rail")).values()) < 0.5:
                    print("canopy post left out", c, clear(c))
                    continue
                posts.append((c, e.d, (e.W(u, 0, -0.2)[::2], e.W(u, 0, -T[-1] + 0.1)[::2])))
        for c, d, arm in posts:
            m.box("paint", "#6d767b", c, d, 0.3, 0.3, base, top - 0.2, far=True, top=False)
            RINGS.append([tile, base, top, (c[0] - 0.2, c[1]), (c[0] + 0.2, c[1])])
            if arm:
                m.beam("paint", "#6d767b", (arm[0][0], top - 0.42, arm[0][1]), (arm[1][0], top - 0.42, arm[1][1]), 0.24, True)
                for q in arm:                  # knee braces
                    f = 1.4 / max(1.5, math.dist(c, q))
                    m.beam("paint", "#6d767b", (c[0], top - 1.5, c[1]), (c[0] + (q[0] - c[0]) * f, top - 0.45, c[1] + (q[1] - c[1]) * f), 0.14)
        print("canopy at %s: %d posts, underside %.1f m over the ground" % (ring[0], len(posts), top - 0.55 - gy))
        m.prism("clad", roof, ring, top - 0.3, top - 0.1, sides=False, bottom=True)
        REPORT.append((x0, z0, kind, m.tris() - t0))
        return
    # ---- walls
    brick = kind == "office" and st.get("brick")
    plinth = 0.0 if kind == "cabin" else (1.1 if hw > 5 else 0.45)
    wm = "brick" if brick else "conc" if st.get("conc") else "clad"
    pm = "brick" if brick else "conc"
    for i, e in enumerate(E):
        gp = gaps.get(i, [])
        at = 0.0
        for a, b, h in gp + [(e.L, e.L, 0)]:
            if a - at > 0.02:
                k = max(1, math.ceil((a - at) / 9.0)) if max(abs(dy(e, u) - gy) for u in (at, (at + a) / 2, a)) > 0.5 else 1
                for j in range(k):                  # on sloping ground the plinth steps up the bank with it
                    u0, u1 = at + (a - at) * j / k, at + (a - at) * (j + 1) / k
                    yp = min((dy(e, (u0 + u1) / 2, u1 - u0) if k > 1 else gy) + plinth, top - 0.6)
                    rect(m, pm, PLINTH if not brick else col, e, u0, u1, base, yp, 0.0, True, back=thr)
                    rect(m, wm, col, e, u0, u1, yp, top, 0.0, True, back=thr)
                RINGS.append([tile, base, top, e.W(at, 0)[::2], e.W(a, 0)[::2]])
            if b > a:
                rect(m, wm, col, e, a, b, gy + h, top, 0.0, True, back=True)
                for u in (a, b):
                    slab(m, "paint", "#d8b62c", e, u - 0.12, u + 0.12, gy - 0.3, gy + h, 0.08)
                slab(m, "paint", TRIM, e, a - 0.12, b + 0.12, gy + h, gy + h + 0.3, 0.08)
            at = b
    fr = front_edge(E)
    if kind == "cabin":                    # low flat-roofed site cabin
        band = st.get("band", "#8f979a")
        for e in E:
            slab(m, "paint", band, e, -0.08, e.L + 0.08, top - 0.32, top + 0.06, 0.08, far=True, o0=-0.1)
            if e.L > 2.2:
                dr = [(e.L * 0.5 - 0.6, e.L * 0.5 + 0.6)] if e is fr else []
                windows(m, e, gy + 1.0, 1.1 if e.L > 3 else 0.8, 0.95, 2.1, 0.7, 0.35, rnd, skip=dr)
            if e is fr:
                pdoor(m, e, e.L / 2, gy)
                c = e.W(e.L / 2, 0, 0.55)
                m.box("conc", CONC, (c[0], c[2]), e.d, 1.4, 1.1, base, gy + 0.08, far=False)
        m.prism("paint", "#aeb3b3", ring, top, top + 0.02, sides=False)
    elif kind == "office":                 # rows of windows, flat roof behind a parapet, plant on top
        fl = max(1, round(hw / 3.4))
        for e in E:
            if e.L < 3:
                continue
            for k in range(fl):
                dr = [(e.L * 0.5 - 1.2, e.L * 0.5 + 1.2)] if e is fr and k == 0 else []
                if gy + hw * k / fl + 0.6 < max(dy(e, u) for u in (0, e.L / 2, e.L)):       # this floor is in the bank here
                    continue
                windows(m, e, gy + hw * k / fl + 1.0, 1.7, min(1.5, hw / fl - 1.4), 2.6, 0.9, 0.4, rnd, skip=dr)
            slab(m, "paint", TRIM, e, -0.1, e.L + 0.1, top - 0.35, top + 0.05, 0.1, far=True, o0=-0.2)
        fy = dy(fr, fr.L / 2, 2.2)
        c = fr.W(fr.L / 2, 0, 0.9)
        rect(m, "lit", "#20282e", fr, fr.L / 2 - 1.1, fr.L / 2 + 1.1, fy + 0.05, fy + 2.35, 0.05, far=False)
        for u in (-1.1, 0, 1.1):
            slab(m, "paint", "#dfe1df", fr, fr.L / 2 + u - 0.05, fr.L / 2 + u + 0.05, fy + 0.05, fy + 2.4, 0.09)
        m.box("paint", TRIM, (c[0], c[2]), fr.d, 3.2, 1.8, fy + 2.5, fy + 2.7, far=False, bottom=True)
        m.prism("conc", st.get("roof", "#8e8f8b"), ring, top - 0.25, top - 0.1, sides=False)
    else:                                  # shed / block / kiosk
        rise = max(0.0, hr - hw)
        big = A > 260
        four = n == 4
        slope = rise / max(1.0, min(E[0].L, E[1].L) / 2) if four else 9
        pitched = four and 0.3 < rise and slope < 0.36 and kind == "shed"
        if four and kind == "shed" and rise > 0.3 and not pitched:      # something stands on the roof
            pitched = False
        for e in E:                        # corner flashings, eaves gutter
            slab(m, "paint", TRIM, e, -0.06, 0.24, base, top, 0.06)
            slab(m, "paint", TRIM, e, e.L - 0.24, e.L + 0.06, base, top, 0.06)
            slab(m, "paint", st.get("band", TRIM), e, -0.1, e.L + 0.1, top - (0.45 if big else 0.25), top + 0.04, 0.12, far=True, o0=-0.05)
        if pitched:
            a, b, c, d, r0, r1 = gable(m, ring, top, rise, roof, over=0.3)
            for p, q, r in ((d, a, r0), (b, c, r1)):
                m.face(wm, col, [(q[0], top, q[1]), (p[0], top, p[1]), (r[0], top + rise, r[1])])
            L = math.dist(a, b)
            if big and st.get("lights", True):     # translucent sheets
                k = max(2, int(L / 9))
                for j in range(k):
                    u = (j + 0.5) / k
                    du = 0.6 / L
                    for v in ((-0.82, -0.3), (0.3, 0.82)):
                        q = [on_roof(a, b, c, d, top, rise, u + du, v[0]), on_roof(a, b, c, d, top, rise, u - du, v[0]), on_roof(a, b, c, d, top, rise, u - du, v[1]), on_roof(a, b, c, d, top, rise, u + du, v[1])]
                        m.face("paint", "#d5dcd8", q, False)
            ax = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            if big:
                m.box("paint", TRIM, ((r0[0] + r1[0]) / 2, (r0[1] + r1[1]) / 2), ax, L, 0.7, top + rise - 0.12, top + rise + 0.12, far=False)
                for j in range(int(L / 26)):
                    u = (j + 0.5) / max(1, int(L / 26)) * L
                    m.box("paint", "#b9bebe", (r0[0] + ax[0] * u, r0[1] + ax[1] * u), ax, 3.0, 1.3, top + rise, top + rise + 0.8, far=False)
        else:
            m.prism("conc" if not big else "clad", roof, ring, top - 0.2, top - 0.08, sides=False)
            if rise > 1.0:                 # plant to the measured top
                f = fr
                cx, cz = sum(p[0] for p in ring) / n, sum(p[1] for p in ring) / n
                su, sv = min(f.L * 0.45, 30), min(A / f.L * 0.4, 22)
                if inside((cx, cz), ring):
                    m.box("clad", st.get("plant", "#9ea5a7"), (cx, cz), f.d, su, sv, top - 0.2, gy + hr)
                    if big:
                        for s in (-1, 1):
                            c = (cx + f.d[0] * s * su * 0.68, cz + f.d[1] * s * su * 0.68)
                            if inside(c, ring):
                                m.box("paint", "#8b9396", c, f.d, su * 0.18, sv * 0.5, top - 0.2, top + rise * 0.4, far=False)
        if kind == "kiosk" or A < 90:      # equipment house: double doors and louvres
            slab(m, "paint", "#66727a", fr, fr.L * 0.3 - 0.85, fr.L * 0.3 + 0.85, gy + 0.05, gy + min(2.4, hw - 0.4), 0.06)
            rect(m, "paint", DARK, fr, fr.L * 0.3 - 0.02, fr.L * 0.3 + 0.02, gy + 0.05, gy + min(2.4, hw - 0.4), 0.07, far=False)
            for e in E:
                if e.L > 4 and hw > 2.2:
                    for u in ((0.62, 0.8) if e.L > 8 else (0.72,)):
                        slab(m, "paint", "#5b6468", e, e.L * u - 0.6, e.L * u + 0.6, gy + 1.0, gy + min(2.0, hw - 0.6), 0.05)
                        for k in range(3):
                            slab(m, "paint", "#79848a", e, e.L * u - 0.6, e.L * u + 0.6, gy + 1.1 + k * 0.28, gy + 1.2 + k * 0.28, 0.09)
        elif not st.get("nodoors"):
            for e, every in ((fr, 17.0), (max((q for q in E if q is not fr), key=lambda q: q.L), 34.0)):
                if any(E[i] is e for i in gaps):
                    continue
                k = max(1, min(7, int(e.L / every)))
                for j in range(k):
                    u = (j + 0.5) * e.L / k
                    w = min(4.6, e.L * 0.35)
                    y = dy(e, u, w)
                    h = min(5.0, top - y - 1.0)
                    if e.L > 9 and h > 2.6:
                        shutter(m, e, u, y, w, h)
                        pdoor(m, e, u + w / 2 + 1.7, dy(e, u + w / 2 + 1.7))
                    elif h > 1.4:
                        pdoor(m, e, u, y)
            if hw > 9 and big:             # louvre bands high on the long walls
                for i, e in enumerate(E):
                    if e.L > 18:
                        k = int(e.L / 15)
                        for j in range(k):
                            u = (j + 0.5) * e.L / k
                            slab(m, "paint", "#6f787c", e, u - 2.2, u + 2.2, gy + hw * 0.7, gy + hw * 0.7 + 1.6, 0.07)
                            for t in range(3):
                                slab(m, "paint", "#8d979b", e, u - 2.2, u + 2.2, gy + hw * 0.7 + 0.2 + t * 0.5, gy + hw * 0.7 + 0.35 + t * 0.5, 0.12)
            if hw > 12 and big:            # downpipes and a panel joint
                for e in E:
                    for j in range(1, int(e.L / 12) + 1):
                        u = j * e.L / (int(e.L / 12) + 1)
                        slab(m, "paint", TRIM, e, u - 0.09, u + 0.09, base, top - 0.4, 0.14)
        yl = min(dy(fr, fr.L * 0.5) + 5.9, top - 0.5)
        w = fr.W(fr.L * 0.5, 0, 0.15)      # a lamp over the front door
        m.box("paint", DARK, (w[0], w[2]), fr.d, 0.5, 0.3, yl, yl + 0.2, far=False)
        m.box("lamp", "#f4ecd0", (w[0], w[2]), fr.d, 0.4, 0.22, yl - 0.05, yl, far=False, bottom=True, top=False)
    REPORT.append((x0, z0, kind, m.tris() - t0))

# ---- what each building is

SPECIAL = {       # first point of the outline -> style; everything else is chosen by size and tag in style()
    (11052.6, -5510.7): dict(kind="block", col="#8fa1ad", roof="#5e6467", plant="#4f565a", what="Medway Power Station, main hall"),
    (11133.0, -5506.6): dict(kind="block", col="#b9bfc1", roof="#5e6467", plant="#4f565a", what="Medway Power Station, end hall"),
    (11198.0, -5517.0): dict(kind="shed", col="#b3b8b9", roof="#8f8b84", what="Medway Power Station, east shed"),
    (11054.5, -5578.6): dict(kind="shed", col="#c9cccb", roof="#e2e3e0", what="Medway Power Station, white-roofed shed"),
    (11200.3, -5392.4): dict(kind="shed", col="#bcc1bc", roof="#a4a8a8", what="long hall beside the power station"),
    (10966.1, -5010.7): dict(kind="shed", col="#c3c7c8", what="port shed 1 (Shed 2 on the map)"),
    (11019.2, -5009.8): dict(kind="shed", col="#c3c7c8", what="port shed 2"),
    (11072.8, -5008.4): dict(kind="shed", col="#c3c7c8", what="port shed 3"),
    (11124.8, -5007.4): dict(kind="shed", col="#c3c7c8", what="port shed 4"),
    (10996.4, -5372.1): dict(kind="shed", col="#b1b7b9", what="long rail shed"),
    (11246.9, -5095.4): dict(kind="shed", what="shed east of the port road, no measured height"),
    (10852.9, -5696.5): dict(kind="shed", col="#d0d2ce", what="large shed by the port gate"),
    (10856.5, -5466.9): dict(kind="office", col="#4f5b55", what="dark grey-green office by the port road (which outline: assumed)"),
    (10926.9, -5576.6): dict(kind="office", roof="#5f7f63", what="Railway House (green flat roof from the map; walls unseen)"),
    (10340.4, -6027.1): dict(kind="canopy", col="#b1b7b9", what="roof over the sidings"),
    (11161.9, -5377.2): dict(kind="canopy", col="#c3c7c8", what="gate roof, roads run under it"),
    (12428.1, -5895.8): dict(kind="block", col="#b1b7b9", what="Grain CHP, main hall"),
    (12317.9, -5907.0): dict(kind="block", col="#a3aaad", what="Grain CHP, block 1"),
    (12364.7, -5936.1): dict(kind="block", col="#a3aaad", what="Grain CHP, block 2"),
    (12285.6, -5866.4): dict(kind="block", col="#a3aaad", what="Grain CHP, block 3"),
    (12282.4, -5919.1): dict(kind="block", what="Grain CHP, low block"),
    (12344.8, -6074.6): dict(kind="block", what="Grain CHP, north block"),
    (12979.0, -5529.1): dict(kind="block", col="#c3c7c8", nodoors=False, what="converter halls (two outlines)"),
    (13022.4, -5591.7): dict(kind="block", col="#c3c7c8", what="converter hall"),
    (12998.1, -5556.7): dict(kind="block", col="#c3c7c8", what="converter hall"),
    (12996.8, -5554.7): dict(kind="block", col="#b1b7b9", what="converter control building"),
    (11756.6, -7150.9): dict(kind="block", hw=18.0, hr=19.0, col="#4c7cab", roof="#8ea3b5", band="#e6e8e6", what="newer converter hall 1 (height assumed)"),
    (11670.9, -7221.8): dict(kind="block", hw=18.0, hr=19.0, col="#e4e6e4", what="newer converter hall 2 (height assumed)"),
    (11841.5, -7280.9): dict(kind="shed", hw=12.0, hr=13.5, col="#e4e6e4", band="#4c7cab", what="newer switch hall (height assumed)"),
    (11770.8, -7362.6): dict(kind="shed", hw=9.0, hr=10.2, col="#4c7cab", what="newer hall (height assumed)"),
    (10542.3, -6900.4): dict(kind="shed", col="#bcc1bc", what="gas terminal compressor house"),
    (10919.4, -6845.7): dict(kind="shed", col="#bcc1bc", what="gas terminal compressor house"),
    (10439.7, -6643.3): dict(kind="block", col="#b1b7b9", what="tall square block, gas terminal"),
    (11802.0, -6686.1): dict(kind="ruin", what="Home Farm, ruin"),
    (10401.0, -6182.5): dict(kind="signalbox", what="signal box at the crossing"),
    (10217.2, -6187.9): dict(kind="office", what="Maritime House"),
    (10534.4, -6469.4): dict(kind="office", what="Faraday House"),
}
TANKS = [(10201.8, -6697.3), (10141.1, -6618.8), (10283.8, -6635.7), (10221.2, -6557.2), (10459.2, -7017.6), (10532.3, -7133.6), (10675.7, -6992.0), (11102.2, -6950.8)]
ROUND = [(11176.4, -6806.3), (10863.7, -6710.9)]   # LmRainham._tank draws these (see the script)

def scope(x, z):
    if x < 10000 or x > 13100 or z > -4650 or z < -7520:
        return False
    if x > 12300 and z < -6950:
        return False
    return not (x > 12450 and z < -6600)

def style(g, ring):
    k = next((s for p, s in SPECIAL.items() if math.dist(p, ring[0]) < 0.3), None)
    if k:
        return dict(k)
    A = abs(area(ring))
    c = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    hw = float(g.get("_hw", 30)) / 10
    if 10280 < c[0] < 10450 and -6200 < c[1] < -6100:       # the site cabins by the crossing
        return dict(kind="cabin", col="#e4e5e1", band=GREEN)
    if g["building"] in ("office", "retail") or (A > 90 and "name" in g and g["building"] == "yes"):
        return dict(kind="office" if A > 120 or hw > 3.6 else "cabin")
    if A < 130 and hw <= 3.0:
        return dict(kind="cabin" if int(ring[0][0] * 3 + ring[0][1]) % 3 == 0 else "kiosk", col="#dcddd8" if int(ring[0][0]) % 2 else None)
    if A < 130:
        return dict(kind="kiosk")
    return dict(kind="shed")


# ------------------------------------------------------------------------------------------------ the site

GROUPS, SKIP, DOUBLE = {}, [], []
WHAT = []

def build_all():
    for key, g, ring in blds:
        c = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
        if not scope(*c) or ring[0] in TANKS:
            continue
        SKIP.append((key, ring[0]))
        if ring[0] in ROUND:
            a = area(ring)
            cx = sum((ring[k - 1][0] + ring[k][0]) * (ring[k - 1][0] * ring[k][1] - ring[k][0] * ring[k - 1][1]) for k in range(len(ring))) / (6 * a)
            cz = sum((ring[k - 1][1] + ring[k][1]) * (ring[k - 1][0] * ring[k][1] - ring[k][0] * ring[k - 1][1]) for k in range(len(ring))) / (6 * a)
            print("round outline %s: centre %.2f, %.2f radius %.2f" % (ring[0], cx, cz, math.sqrt(abs(a) / math.pi)))
            continue
        st = style(g, ring)
        if st["kind"] == "signalbox":
            continue
        i, j = [int(q) for q in key.split("_")]
        q = (min(1, max(0, int((c[0] - i * 1000) // 500))), min(1, max(0, int((c[1] - j * 1000) // 500))))
        gk = (key, q)
        if gk not in GROUPS:
            GROUPS[gk] = Mesh("%s_b%d_%d%s" % (P, i, -j, "abcd"[q[0] + 2 * q[1]]), i * 1000 + 250 + 500 * q[0], j * 1000 + 250 + 500 * q[1])
        building(GROUPS[gk], key, g, ring, st)
        if "what" in st:
            WHAT.append((st["what"], ring[0], c, GROUPS[gk].name))

def power_station(m, tile):
    """The two boilers with their stacks, and the thin mast. Places: bearings 163.4, 168.1 and 164.2 degrees from the
    junction (survey views 9 and 10) crossed with the tall lidar returns south of the main hall (23.6 to 24.3 m)."""
    gy = 4.7
    u = (0.0506, 0.9987)                                    # the hall's short side, running south
    for cx, cz in ((11099.0, -5455.5), (11063.0, -5455.5)):
        m.box("clad", "#a9afb1", (cx, cz), u, 34, 13, gy - 1, gy + 19.5, topcol="#8f8b84")
        m.box("clad", "#9ea5a7", (cx, cz - 3), u, 22, 9, gy + 19.5, gy + 24.0, topcol="#8f8b84")
        for k in range(5):                                  # frames up the casing
            for s in (-1, 1):
                p = (cx + u[0] * (-15 + 7.5 * k) - u[1] * s * 6.6, cz + u[1] * (-15 + 7.5 * k) + u[0] * s * 6.6)
                m.box("paint", TRIM, p, u, 0.35, 0.35, gy, gy + 19.5, far=False, top=False)
        for h in (7.0, 13.0, 19.5):                         # walkways
            m.box("paint", "#7b8387", (cx, cz), u, 36, 15, gy + h, gy + h + 0.18, far=False, bottom=True)
        RINGS.append([tile, gy - 1, gy + 24] + [(cx + u[0] * a * 17 - u[1] * b * 6.5, cz + u[1] * a * 17 + u[0] * b * 6.5) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))])
    for cx, cz in ((11105.0, -5434.0), (11068.0, -5433.0)):
        stack(m, tile, (cx, cz), gy, 75.0, 4.0, "#8b9195", "#b9bcba", 20)
    stack(m, tile, (11061.0, -5565.0), gy, 55.0, 1.3, "#c6c9c8", "#2c2e30", 12, plain=True)
    # white flat tank with a stair winding up it, at the foot of the western stack
    c, r = (11055.0, -5431.0), 5.0
    m.cyl("paint", "#e6e8e6", c, gy - 0.5, gy + 7.0, r, n=20)
    for k in range(16):
        t = math.radians(20 + k * 9)
        m.box("paint", "#7f868a", (c[0] + math.cos(t) * (r + 0.4), c[1] + math.sin(t) * (r + 0.4)), (-math.sin(t), math.cos(t)), 0.85, 0.8, gy + 0.3 + k * 0.42, gy + 0.36 + k * 0.42, far=False, bottom=True)
        m.beam("paint", "#7f868a", (c[0] + math.cos(t) * (r + 0.8), gy + 1.3 + k * 0.42, c[1] + math.sin(t) * (r + 0.8)), (c[0] + math.cos(t + 0.157) * (r + 0.8), gy + 1.72 + k * 0.42, c[1] + math.sin(t + 0.157) * (r + 0.8)), 0.06)
    RINGS.append([tile, gy - .5, gy + 7] + [(c[0] + math.cos(math.tau * i / 8) * r, c[1] + math.sin(math.tau * i / 8) * r) for i in range(9)])

def stack(m, tile, c, gy, h, r, col, cap, n, plain=False):
    """A round chimney from the ground: pale ring and dark band near the top, ribbed platforms (none on a plain one)."""
    k = 0.96 if plain else 0.86
    m.cyl("paint", col, c, gy - 1, gy + h * k, r * 1.02, r, n, top=False)
    m.cyl("paint", cap, c, gy + h * k, gy + h * (0.93 if not plain else 1.0), r, r, n, top=False)
    if not plain:
        m.cyl("paint", "#4b5054", c, gy + h * 0.93, gy + h * 0.96, r, r, n, top=False)
        m.cyl("paint", col, c, gy + h * 0.96, gy + h, r, r, n, top=False)
        for f in (0.45, 0.7, 0.86, 0.93):
            m.cyl("paint", "#5a6064", c, gy + h * f, gy + h * f + 0.35, r + 0.9, r + 0.9, n, far=f > 0.8)
            m.cyl("paint", "#5a6064", c, gy + h * f - 1.2, gy + h * f, r + 0.05, r + 0.9, n, far=False, top=False)
            m.cyl("fence", "#8a9195", c, gy + h * f + 0.35, gy + h * f + 1.4, r + 0.85, r + 0.85, n, far=False, top=False)
        m.beam("paint", "#6f767a", (c[0] + r + 0.3, gy + 2.5, c[1]), (c[0] + r + 0.3, gy + h * 0.93, c[1]), 0.45)
    m.cyl("paint", "#232527", c, gy + h - 0.3, gy + h - 0.2, r * 0.97, r * 0.97, n)
    RINGS.append([tile, gy - 1, gy + h] + [(c[0] + math.cos(math.tau * i / 8) * r, c[1] + math.sin(math.tau * i / 8) * r) for i in range(9)])

# ---- props -------------------------------------------------------------------------------------------------

LAMPS, SIGNS, PROPS, BAD, HEDGE = [], [], [], [], []
NEED = {"road": 1.0, "rail": 1.6, "foot": 0.35}

COUNT = {}
def counted(fn):
    def f(m, *a, **k):
        t = m.tris()
        v = fn(m, *a, **k)
        COUNT[fn.__name__] = max(COUNT.get(fn.__name__, 0), m.tris() - t)
        return v
    return f

def ok(p, what, need=NEED, r=0.0):
    c = clear(p)
    low = [(k, round(c[k] - r, 2)) for k in need if c[k] - r < need[k]]
    if low:
        BAD.append((what, p, low))
    PROPS.append((what, p, {k: round(v, 1) for k, v in c.items() if v < 80}))
    HEIGHTS.append((what, p[0], p[1], ground(*p), "%.1f" % ground(*p)))
    return ground(*p)

def unit(deg):
    """Compass bearing -> (x, z)."""
    r = math.radians(deg)
    return (math.sin(r), -math.cos(r))

@counted
def plate(m, c, face, w, h, y, col, back="#8b9194", border=None, t=0.04):
    """A sign plate facing the bearing `face`, bottom at y."""
    n = unit(face)
    u = (n[1], -n[0])                                       # to the right as you look at it
    def Q(a, b, yy, o):
        return (c[0] + u[0] * a + n[0] * o, yy, c[1] + u[1] * a + n[1] * o)
    m.box("paint", back, c, u, w, t, y, y + h)
    if border:
        m.face("paint", border, [Q(-w / 2, 0, y, t / 2 + .003), Q(w / 2, 0, y, t / 2 + .003), Q(w / 2, 0, y + h, t / 2 + .003), Q(-w / 2, 0, y + h, t / 2 + .003)])
    b = 0.05 if border else 0
    m.face("paint", col, [Q(-w / 2 + b, 0, y + b, t / 2 + .008), Q(w / 2 - b, 0, y + b, t / 2 + .008), Q(w / 2 - b, 0, y + h - b, t / 2 + .008), Q(-w / 2 + b, 0, y + h - b, t / 2 + .008)])
    return Q

def flat(m, Q, col, pts, y, o=0.03):
    """Flat shape on a plate: pts (a to the right, height above y)."""
    s = area(pts)
    m.face("paint", col, [Q(a, 0, y + b, o) for a, b in (pts if s > 0 else pts[::-1])], False)

@counted
def wigwag(m, x, z, face, tile):
    """Crossing light: black board edged red and white, two red lamps side by side, on a white post."""
    gy = ok((x, z), "crossing light")
    n = unit(face)
    u = (-n[1], n[0])
    m.cyl("paint", "#e9e9e5", (x, z), gy - 0.4, gy + 3.35, 0.075, n=8, farn=4)
    c = (x + n[0] * 0.12, z + n[1] * 0.12)
    y = gy + 2.15
    m.box("paint", "#1a1b1c", c, u, 1.15, 0.05, y, y + 0.95)
    def q(a0, a1, b0, b1, col, o):
        m.face("paint", col, [(c[0] + u[0] * a + n[0] * o, y + b, c[1] + u[1] * a + n[1] * o) for a, b in ((a1, b0), (a0, b0), (a0, b1), (a1, b1))], True)
    k = 0
    for i in range(8):                                      # the chequered edge
        a = -0.575 + i * 1.15 / 8
        for b0, b1 in ((0, 0.1), (0.85, 0.95)):
            q(a, a + 1.15 / 8, b0, b1, "#c8262b" if (i + (b0 > 0)) % 2 else "#f0f0ec", 0.03)
    for i in range(6):
        b = 0.1 + i * 0.125
        for a0, a1 in ((-0.575, -0.475), (0.475, 0.575)):
            q(a0, a1, b, b + 0.125, "#c8262b" if (i + (a0 > 0)) % 2 else "#f0f0ec", 0.03)
    for s in (-1, 1):
        l = (c[0] + u[0] * 0.24 * s, c[1] + u[1] * 0.24 * s)
        yy = y + 0.52
        ring = [(math.cos(math.tau * i / 10) * 0.13, math.sin(math.tau * i / 10) * 0.13) for i in range(10)]
        m.face("paint", "#7a1a1a", [(l[0] + u[0] * a + n[0] * 0.05, yy + b, l[1] + u[1] * a + n[1] * 0.05) for a, b in ring[::-1]], False)
        m.box("paint", "#111213", (l[0] + n[0] * 0.14, l[1] + n[1] * 0.14), u, 0.32, 0.22, yy + 0.13, yy + 0.16, far=False, bottom=True)
    m.box("paint", "#d9dad6", (x - n[0] * 0.35, z - n[1] * 0.35), u, 0.5, 0.4, gy - 0.3, gy + 1.15)
    RINGS.append([tile, gy - 0.5, gy + 3, (x - u[0] * .3, z - u[1] * .3), (x + u[0] * .3, z + u[1] * .3)])

@counted
def lamp(m, x, z, face, tile, h=10.0, arm=1.9):
    """Tall grey lamp with a bent arm reaching towards the bearing `face`."""
    gy = ok((x, z), "lamp")
    n = unit(face)
    m.cyl("paint", "#7f868a", (x, z), gy - 0.4, gy + 1.5, 0.11, 0.11, 8, top=False)
    m.cyl("paint", "#8a9195", (x, z), gy + 1.5, gy + h - 0.9, 0.085, 0.06, 8, top=False)
    a = (x, gy + h - 0.9, z)
    b = (x + n[0] * 0.55, gy + h - 0.15, z + n[1] * 0.55)
    c = (x + n[0] * arm, gy + h + 0.05, z + n[1] * arm)
    m.beam("paint", "#8a9195", a, b, 0.09, True)
    m.beam("paint", "#8a9195", b, c, 0.08, True)
    l = (x + n[0] * (arm + 0.3), z + n[1] * (arm + 0.3))
    m.box("paint", "#6f767a", l, n, 0.75, 0.3, gy + h - 0.03, gy + h + 0.12, bottom=False)
    m.box("lamp", "#f4ecd0", l, n, 0.62, 0.24, gy + h - 0.07, gy + h - 0.03, top=False, bottom=True, far=False)
    LAMPS.append((tile, l[0], gy + h - 0.08, l[1], n[0], n[1]))
    RINGS.append([tile, gy - 0.5, gy + 3, (x - .12, z), (x + .12, z)])

class Cells:
    """Long lines beside the road, cut into 125 m squares: each piece changes to its far version by its own distance."""
    def __init__(s):
        s.d = {}
    def __call__(s, p):
        k = (math.floor(p[0] / 125), math.floor(p[1] / 125))
        if k not in s.d:
            s.d[k] = Mesh("%s_side_%d_%d" % (P, k[0], -k[1]), k[0] * 125 + 62, k[1] * 125 + 62)
        return s.d[k]
    def tile(s, p):
        return "%d_%d" % (math.floor(p[0] / 1000), math.floor(p[1] / 1000))
SIDE = Cells()

def fence(m, pts, tile, h=1.9, kind="chain", skip=(), step=3.0):
    """Fence along a line: concrete posts with bent tops and chain link, or timber posts and wires. Broken wherever a
    way runs through it."""
    done, m0 = 0, m
    for a, b in zip(pts, pts[1:]):
        L = math.dist(a, b)
        k = max(1, round(L / step))
        d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        n = (d[1], -d[0])
        P0 = [(a[0] + d[0] * L * i / k, a[1] + d[1] * L * i / k) for i in range(k + 1)]
        good = [min(clear(p, ("road",))["road"], clear(p, ("rail",))["rail"] - 1.2, clear(p, ("foot",))["foot"] + 0.6) > 0.9 for p in P0]
        G = [ground(*p) for p in P0]
        for i, p in enumerate(P0):
            if not good[i]:
                continue
            if isinstance(m0, Cells):
                m, tile = m0(p), m0.tile(p)
            HEIGHTS.append(("fence post", p[0], p[1], G[i], "%.1f" % G[i]))
            if kind == "chain":
                m.box("conc", "#b5b2a8", p, d, 0.12, 0.12, G[i] - 0.4, G[i] + h, far=True)
                t = (p[0] + n[0] * 0.36, G[i] + h + 0.34, p[1] + n[1] * 0.36)
                m.beam("conc", "#b5b2a8", (p[0], G[i] + h - 0.05, p[1]), t, 0.1)
            else:
                m.box("paint", "#6d5b45", p, d, 0.13, 0.13, G[i] - 0.4, G[i] + h + 0.1 * (i % 3), far=False)
            if i < k and good[i + 1]:
                q = P0[i + 1]
                if kind == "chain":
                    f = [(p[0], G[i] + 0.05, p[1]), (q[0], G[i + 1] + 0.05, q[1]), (q[0], G[i + 1] + h, q[1]), (p[0], G[i] + h, p[1])]
                    m.face("fence", "#8d9493", f, True)
                    for t in (0.12, 0.34):                  # wires on the bent tops
                        o = 0.36 * t / 0.34
                        m.beam("paint", "#7d8483", (p[0] + n[0] * o, G[i] + h + t, p[1] + n[1] * o), (q[0] + n[0] * o, G[i + 1] + h + t, q[1] + n[1] * o), 0.025)
                else:
                    for t in (0.35, 0.7, 1.05):
                        m.beam("paint", "#8b8f8c", (p[0], G[i] + t, p[1]), (q[0], G[i + 1] + t, q[1]), 0.03)
                RINGS.append([tile, min(G[i], G[i + 1]) - 0.3, max(G[i], G[i + 1]) + h, p, q])
                done += 1
    return done

@counted
def fingerpost(m, x, z, arms, tile):
    gy = ok((x, z), "coast-path fingerpost")
    m.box("paint", "#3a342c", (x, z), (1, 0), 0.11, 0.11, gy - 0.4, gy + 2.45)
    for k, b in enumerate(arms):
        n = unit(b)
        y = gy + 2.12 - 0.24 * k
        c = (x + n[0] * 0.5, z + n[1] * 0.5)
        m.box("paint", "#2f6b46", c, n, 0.85, 0.04, y, y + 0.2, bottom=True)
        e = (x + n[0] * 0.99, z + n[1] * 0.99)
        m.box("paint", "#eceee8", e, n, 0.12, 0.045, y, y + 0.2, bottom=True)
        for s in (90, -90):
            f = unit(b + s)
            SIGNS.append((tile, "Coast Path", c[0] + f[0] * 0.03, y + 0.1, c[1] + f[1] * 0.03, f[0], f[1], 0.09, "#f2f3ee", 0.75))

KEEP = [(10480.0, -6218.0), (10473.0, -6206.0), (10413.5, -6199.4), (10424.5, -6193.0), (10947.0, -5844.0), (10971.5, -5833.5), (10990.8, -5836.0), (10966.0, -5858.6), (11000.3, -5848.4), (10965.0, -5756.0), (10955.0, -5768.0), (10975.0, -5744.0), (10978.0, -5742.0), (10497.0, -6163.5), (10433.8, -6194.6), (10410.6, -6182.6), (10399.0, -6200.0), (11422.0, -6370.0), (11445.0, -6368.0)]   # props that must stay in view

def tree_belts():
    """The measured tree tops along the road, thickened into the screens the survey saw: poplars and scrub within 7 m of
    each mapped tree, kept off roads, tracks, paths and buildings."""
    rnd = random.Random(2001)
    main = [q for k, w, q, g in ways if g.get("ref") in ("A228", "B2001")]
    segs = [(a, b) for q in main for a, b in zip(q, q[1:])]
    out = []
    rs = [r for _, g, r in blds]
    for x, z, gy, h in trees:
        if not (10150 < x < 12100 and -7000 < z < -5700) or h > 20:
            continue
        d = min((segd((x, z), a, b) for a, b in segs if abs(a[0] - x) < 90 and abs(a[1] - z) < 90), default=999)
        near_port = 10900 < x < 11220 and -5960 < z < -5700
        if d > (125 if near_port else 62):
            continue
        for k in range(11 if near_port else 7):
            r, t = 2.0 + rnd.random() * (9.0 if near_port else 6.5), rnd.random() * math.tau
            p = (x + math.cos(t) * r, z + math.sin(t) * r)
            tall = k < (6 if near_port else 3)
            c = clear(p)
            if c["road"] < (4.2 if tall else 2.6) or c["rail"] < 3.6 or c["foot"] < (3.2 if tall else 2.4):
                continue
            if any(abs(q[0][0] - p[0]) < 160 and abs(q[0][1] - p[1]) < 160 and (inside(p, q) or min(segd(p, q[i - 1], q[i]) for i in range(len(q))) < (4.0 if tall else 2.5)) for q in rs):
                continue
            if any(math.dist(p, q) < 11 for q in KEEP):
                continue
            if any(math.dist(p, (o[1], o[3])) < 1.6 for o in out[-60:]):
                continue
            hh = max(5.0, h * (0.75 + rnd.random() * 0.35)) if tall else 1.5 + rnd.random() * 1.9
            out.append(("poplar" if tall and rnd.random() < 0.72 else "bush", p[0], ground(*p) - 0.15, p[1], hh, rnd.random()))
    return out

def plants():
    """Two small plants, 8 m and 2 m high as modelled, for the belts (leaf material from the game's foliage shader)."""
    def blob(m, c, y0, r, h, n, col, prof, sd):
        rows = len(prof)
        rnd = random.Random(sd)
        ring = []
        for j in range(rows + 1):
            t = min(j / (rows - 1) * 0.93, 0.93) if j < rows else 1.0
            rr = r * prof[j] if j < rows else 0.0
            ring.append([(c[0] + math.cos(math.tau * (i + 0.5 * (j % 2)) / n) * rr * (0.82 + rnd.random() * 0.36), y0 + h * t, c[1] + math.sin(math.tau * (i + 0.5 * (j % 2)) / n) * rr * (0.82 + rnd.random() * 0.36)) for i in range(n)])
        def N(q):                                           # rounded shading from the middle of the plant
            w = (q[0] - c[0], (q[1] - y0 - h * 0.45) * r / h * 1.6, q[2] - c[1])
            l = math.sqrt(sum(t * t for t in w)) or 1.0
            return tuple(t / l for t in w)
        for j in range(rows):
            o = j % 2
            for i in range(n):
                a, b = ring[j][i], ring[j][(i + 1) % n]
                c0, d = ring[j + 1][(i + o) % n], ring[j + 1][(i + 1 + o) % n]
                m.face("leaf", col, [b, a, c0], n=[N(b), N(a), N(c0)])
                if j < rows - 1:
                    m.face("leaf", col, [b, c0, d], n=[N(b), N(c0), N(d)])
    p = Mesh(P + "_poplar", 0, 0)
    p.cyl("paint", "#4b3f33", (0, 0), 0, 1.7, 0.16, 0.12, 5, top=False)
    blob(p, (0, 0), 0.8, 1.15, 7.2, 7, "#ffffff", (0.35, 0.95, 1.0, 0.95, 0.85, 0.5), 4)
    blob(p, (0.55, 0.35), 0.9, 0.85, 4.9, 6, "#e6ecd8", (0.4, 1.0, 0.95, 0.55), 8)
    t = Mesh(P + "_thorn", 0, 0)                            # broad small-leaved tree, 7 m, leaves nearly to the ground
    t.cyl("paint", "#4b3f33", (0, 0), 0, 1.5, 0.17, 0.12, 5, top=False)
    blob(t, (0, 0), 0.7, 2.3, 6.3, 8, "#eef0dc", (0.5, 0.95, 1.0, 0.8, 0.45), 11)
    blob(t, (1.3, -0.7), 0.6, 1.6, 4.3, 7, "#dbe2c6", (0.6, 1.0, 0.9, 0.5), 12)
    blob(t, (-1.1, 0.9), 0.5, 1.5, 3.7, 6, "#e6ead0", (0.6, 1.0, 0.85), 13)
    b = Mesh(P + "_bush", 0, 0)
    blob(b, (0, 0), -0.2, 1.3, 2.2, 8, "#f0ecd6", (0.85, 1.0, 0.92, 0.55), 2)
    blob(b, (1.2, 0.6), -0.2, 1.0, 1.6, 7, "#dfe6c8", (0.9, 1.0, 0.6), 3)
    return p, b, t

def crossing(m, tile):
    # lights: both sides of the road on each approach
    wigwag(m, 10377.0, -6197.6, 272, tile)
    wigwag(m, 10379.5, -6181.9, 280, tile)
    wigwag(m, 10412.5, -6183.4, 92, tile)
    wigwag(m, 10424.5, -6192.9, 80, tile)
    # short white posts beside the tarmac
    for x, z in ((10366.0, -6200.4), (10369.8, -6199.0), (10373.4, -6198.3), (10371.0, -6183.6), (10375.2, -6182.6), (10383.6, -6181.7), (10388.0, -6181.5),
                 (10416.8, -6183.8), (10420.8, -6182.8), (10424.8, -6181.6), (10428.8, -6191.2), (10432.8, -6189.6)):
        gy = ok((x, z), "white post")
        m.box("paint", "#eeeeea", (x, z), (1, 0), 0.14, 0.14, gy - 0.3, gy + 1.05)
        m.box("paint", "#c8262b", (x, z), (1, 0), 0.15, 0.15, gy + 0.8, gy + 0.92, far=False, top=False)
    # tall white mast with a camera
    x, z = 10413.5, -6199.4
    gy = ok((x, z), "camera mast")
    m.cyl("paint", "#eceeec", (x, z), gy - 0.4, gy + 8.2, 0.12, 0.08, 8)
    m.box("paint", "#e4e6e4", (x - 0.4, z + 0.25), unit(238), 0.5, 0.18, gy + 7.75, gy + 7.95, bottom=True)
    m.box("paint", "#1c1e20", (x - 0.63, z + 0.39), unit(238), 0.06, 0.14, gy + 7.77, gy + 7.93, far=False)
    m.box("paint", "#d9dad6", (x + 0.5, z + 0.2), (1, 0), 0.6, 0.45, gy - 0.3, gy + 1.25)
    RINGS.append([tile, gy - .5, gy + 3, (x - .15, z), (x + .15, z)])
    # gate cabin: cream boards standing upright, wide low windows, slate-grey roof with white bargeboards, name strip
    r = [(10401.0, -6182.5), (10403.9, -6180.5), (10402.3, -6178.2), (10399.4, -6180.2)]
    gy, hw = 2.7, 2.7
    E = [Edge(r[i], r[(i + 1) % 4], r) for i in range(4)]
    fr = E[3]                                               # the gable end towards drivers from the west
    for e in E:
        rect(m, "paint", "#ddd6c0", e, 0, e.L, gy - 0.8, gy + hw)
        k = int(e.L / 0.3)
        for i in range(k):
            slab(m, "paint", "#e9e3cf", e, (i + 0.1) * e.L / k, (i + 0.9) * e.L / k, gy + 0.1, gy + hw, 0.025)
        slab(m, "paint", "#f1efe6", e, 0.25, e.L - 0.25, gy + 0.98, gy + 2.02, 0.05)
        for i in range(3):
            u0 = 0.32 + i * (e.L - 0.64) / 3
            rect(m, "lit" if e is E[3] else "glass", "#20282e", e, u0 + 0.03, u0 + (e.L - 0.64) / 3 - 0.03, gy + 1.05, gy + 1.95, 0.06)
        RINGS.append([tile, gy - .8, gy + hw, r[E.index(e)], r[(E.index(e) + 1) % 4]])
    slab(m, "paint", "#2f6f78", fr, 0.3, fr.L - 0.3, gy + 2.18, gy + 2.5, 0.09, far=True)
    q = fr.W(fr.L / 2, gy + 2.34, 0.11)
    SIGNS.append((tile, "Grain Crossing", *q, *fr.n, 0.17, "#f2f3ee", fr.L - 0.8))
    a, b, c, d, r0, r1 = gable(m, r, gy + hw, 0.8, "#8b9093", over=0.3)
    for p, q, t in ((d, a, r0), (b, c, r1)):
        m.face("paint", "#ddd6c0", [(q[0], gy + hw, q[1]), (p[0], gy + hw, p[1]), (t[0], gy + hw + 0.8, t[1])])
        o = [(t[k] - (r0[k] + r1[k]) / 2) for k in (0, 1)]
        l = math.hypot(*o); o = (o[0] / l * 0.06, o[1] / l * 0.06)
        for e in (p, q):
            m.beam("paint", "#f3f2ec", (e[0] + o[0], gy + hw - 0.05, e[1] + o[1]), (t[0] + o[0], gy + hw + 0.75, t[1] + o[1]), 0.16, True)
        m.box("paint", "#f3f2ec", (t[0] + o[0], t[1] + o[1]), (1, 0), 0.09, 0.09, gy + hw + 0.6, gy + hw + 1.3, far=False)
    # swing gates, open: one lies along each side of the road, across the track
    for A, B in (((10393.6, -6195.9), (10383.9, -6195.7)), ((10401.2, -6184.4), (10410.4, -6184.2))):
        swing_gate(m, A, B, tile)
    # tall old white gate posts: the northern one carries stays and a ladder
    for (x, z), h in (((10394.4, -6196.0), 5.2), ((10400.8, -6184.5), 3.4)):
        gy = ok((x, z), "gate post", dict(road=0.6))
        m.box("paint", "#efeee8", (x, z), (1, 0), 0.38, 0.38, gy - 0.5, gy + h)
        m.box("paint", "#e2e0d8", (x, z), (1, 0), 0.52, 0.52, gy + h, gy + h + 0.12)
        RINGS.append([tile, gy - .5, gy + h, (x - .19, z), (x + .19, z)])
        if h > 5:
            for t, w in (((10388.7, -6195.8), 1.45), ((10384.2, -6195.7), 1.45)):
                m.beam("paint", "#d5d5cf", (x, gy + h - 0.2, z), (t[0], ground(*t) + w, t[1]), 0.05)
            for s0 in (-0.2, 0.2):
                m.beam("paint", "#dcdbd4", (x + s0, gy, z - 0.45), (x + s0, gy + h - 0.3, z - 0.25), 0.05)
            for k in range(11):
                m.beam("paint", "#dcdbd4", (x - 0.2, gy + 0.4 + k * 0.42, z - 0.44 + k * 0.017), (x + 0.2, gy + 0.4 + k * 0.42, z - 0.44 + k * 0.017), 0.04)
    # white relay boxes and a green cabinet on the north side
    for x, z, w, h, col in ((10398.6, -6200.2, 1.3, 1.5, "#e9eae6"), (10401.4, -6200.0, 0.8, 1.2, "#e9eae6"), (10433.8, -6194.6, 1.6, 1.5, "#3f6a4d")):
        gy = ok((x, z), "relay box", r=w / 2)
        m.box("paint", col, (x, z), (1, 0), w, 0.6, gy - 0.3, gy + h)
        m.box("paint", "#c9cbc7" if col[1] == "e" else "#355c42", (x, z), (1, 0), w + 0.1, 0.7, gy + h, gy + h + 0.06, far=False)
        RINGS.append([tile, gy - .3, gy + h, (x - w / 2, z), (x + w / 2, z)])
    # boards and the white picket gate beside the cabin
    for (x, z), f, w, h, col, lines in (((10410.6, -6182.6), 20, 0.9, 0.7, "#c8262b", ("WARNING", "Trains cross here")), ((10412.6, -6181.4), 20, 0.9, 1.1, "#f3f3ef", ("STOP", "LOOK", "LISTEN"))):
        gy = ok((x, z), "crossing board", dict(road=0.6, rail=0.8))
        q = unit(f)
        m.cyl("paint", "#e9e9e5", (x, z), gy - 0.4, gy + 2.2, 0.05, n=6)
        Q = plate(m, (x + q[0] * 0.08, z + q[1] * 0.08), f, w, h, gy + 1.15, col, border="#f3f3ef" if col[1] == "c" else "#1c1d1f")
        for k, t in enumerate(lines):
            SIGNS.append((tile, t, *Q(0, 0, gy + 1.15 + h * (len(lines) - k - 0.5) / len(lines), 0.05), *q, 0.15 if len(t) < 9 else 0.08, "#f3f3ef" if col[1] == "c" else "#1c1d1f", w - 0.15))
    P0, P1 = (10405.9, -6180.0), (10407.0, -6179.0)
    L = math.dist(P0, P1)
    d = ((P1[0] - P0[0]) / L, (P1[1] - P0[1]) / L)
    gy = ground(*P0)
    for k in range(int(L / 0.17)):
        m.box("paint", "#f1f0ea", (P0[0] + d[0] * (k + .5) * 0.17, P0[1] + d[1] * (k + .5) * 0.17), d, 0.08, 0.03, gy + 0.05, gy + 1.05, far=False)
    for t in (0.3, 0.85):
        m.beam("paint", "#f1f0ea", (P0[0], gy + t, P0[1]), (P1[0], gy + t, P1[1]), 0.05, True)
    RINGS.append([tile, gy - .3, gy + 1.05, P0, P1])
    # steel crash barrier on the north side east of the crossing, with a blue sign on brown posts beyond it
    n3 = crash_barrier(m, beside("B2001", (10441, -6180), (10492, -6156), -1, 1.2), tile)
    x, z = 10497.0, -6163.5
    gy = ok((x, z), "blue sign", r=0.8)
    q = unit(100)
    for s0 in (-0.6, 0.6):
        m.box("paint", "#6a4a33", (x + q[1] * s0, z - q[0] * s0), q, 0.1, 0.1, gy - 0.4, gy + 2.2)
    plate(m, (x + q[0] * 0.08, z + q[1] * 0.08), 100, 1.7, 0.9, gy + 1.2, "#2458a0", border="#f3f3ef")
    for x, z, h in ((10397.6, -6182.2, 1.1), (10397.2, -6180.6, 1.3), (10397.7, -6179.0, 2.6), (10399.0, -6177.7, 2.4), (10400.4, -6176.6, 2.3), (10395.9, -6181.5, 1.0), (10395.6, -6179.6, 1.2)):
        HEDGE.append(("bush", x, ok((x, z), "ivy", dict(rail=1.2, road=1.0, foot=0.2), 0.0) - 0.1, z, h, (x * 7.3) % 0.3))
    # two white ribbed cabins north-east of the crossing: the long one is on the map
    u = (0.8432, 0.5376)
    for c, su, sv, h in (((10484.6, -6214.6), 3.0, 2.4, 2.4),):
        gy = ok(c, "small white cabin", r=1.6)
        white_cabin(m, c, u, su, sv, gy, h, tile)
    # loose steel mesh panels standing in concrete feet
    for a, b in zip([(10448.0, -6190.2), (10451.3, -6188.8), (10454.6, -6187.3), (10457.9, -6185.7)], [(10451.2, -6188.8), (10454.5, -6187.3), (10457.8, -6185.7), (10461.1, -6184.1)]):
        gy = ok(a, "mesh panel")
        g2 = ground(*b)
        m.face("fence", "#a9b0b0", [(a[0], gy + 0.12, a[1]), (b[0], g2 + 0.12, b[1]), (b[0], g2 + 2.0, b[1]), (a[0], gy + 2.0, a[1])], False)
        for p, q in (((a[0], gy + 2.0, a[1]), (b[0], g2 + 2.0, b[1])), ((a[0], gy + 0.12, a[1]), (b[0], g2 + 0.12, b[1])), ((a[0], gy, a[1]), (a[0], gy + 2.0, a[1])), ((b[0], g2, b[1]), (b[0], g2 + 2.0, b[1]))):
            m.beam("paint", "#a5adad", p, q, 0.045)
        m.box("conc", "#8f8c84", a, ((b[1] - a[1]) / 3.6, -(b[0] - a[0]) / 3.6), 0.7, 0.22, gy - 0.1, gy + 0.14, far=False)
    # black and white marker post, and the coast-path post
    x, z = 10391.5, -6180.4
    gy = ok((x, z), "marker post")
    for k in range(6):
        m.box("paint", "#1c1d1f" if k % 2 else "#f0f0ec", (x, z), (1, 0), 0.13, 0.13, gy - 0.3 if k == 0 else gy + k * 0.22, gy + (k + 1) * 0.22, top=k == 5)
    fingerpost(m, 10399.4, -6197.2, (80, 262), tile)
    # fences: concrete posts and chain link round the southern site, timber posts and wire on the northern verge
    n = fence(m, [(10199.1, -6221.6), (10308.3, -6208.7), (10372.5, -6177.6), (10457.8, -6112.1), (10461.9, -6101.2)], tile)
    n2 = fence(m, [(10262.0, -6237.6), (10290.0, -6231.6), (10320.0, -6222.0), (10345.0, -6212.6), (10366.0, -6204.4)], tile, 1.2, "wire")
    print("fence bays: chain link %d, wire %d" % (n, n2))
    # tall grey lamps over the site car park
    for x, z, f in ((10325.0, -6177.5, 150), (10341.0, -6163.5, 200), (10366.0, -6143.5, 210), (10322.0, -6148.0, 60), (10345.5, -6112.0, 90)):
        lamp(m, x, z, f, tile, 9.0, 1.2)

@counted
def white_cabin(m, c, u, su, sv, gy, h, tile):
    v = (-u[1], u[0])
    r = [(c[0] + u[0] * a * su / 2 + v[0] * b * sv / 2, c[1] + u[1] * a * su / 2 + v[1] * b * sv / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    E = [Edge(r[i], r[(i + 1) % 4], r) for i in range(4)]
    m.prism("clad", "#eceeec", r, gy - 0.3, gy + h, topcol="#dfe1df")
    for e in E:
        k = int(e.L / 0.45)
        for i in range(k):
            slab(m, "paint", "#dfe2e0", e, (i + 0.35) * e.L / k, (i + 0.65) * e.L / k, gy + 0.1, gy + h - 0.1, 0.035)
        slab(m, "paint", "#cfd3d1", e, 0, e.L, gy + h - 0.12, gy + h + 0.02, 0.05)
    slab(m, "paint", "#6c767b", E[0], 0.6, 1.5, gy, gy + 2.05, 0.06)
    RINGS.append([tile, gy - .3, gy + h] + r + [r[0]])

def beside(ref, a, b, side, gap):
    """Points beside the road with this ref (or the way list) between the places nearest a and b, `gap` m off its edge.
    side +1 is to the right going along from a to b."""
    pts = []
    W = [(w, q) for k, w, q, g in ways if k == "road" and (g.get("ref") == ref if isinstance(ref, str) else any(q is o for o in ref))]
    t0 = ((b[0] - a[0]), (b[1] - a[1]))
    LL = math.hypot(*t0)
    for w, q in W:
        q = q if (q[-1][0] - q[0][0]) * t0[0] + (q[-1][1] - q[0][1]) * t0[1] > 0 else q[::-1]
        for u, v in zip(q, q[1:]):
            L = math.dist(u, v)
            if L < 0.2:
                continue
            d = ((v[0] - u[0]) / L, (v[1] - u[1]) / L)
            t = ((u[0] - a[0]) * t0[0] + (u[1] - a[1]) * t0[1]) / LL
            if -1 <= t <= LL + 1 and abs((u[0] - a[0]) * t0[1] - (u[1] - a[1]) * t0[0]) / LL < 60:
                pts.append((t, (u[0] - d[1] * side * (w + gap), u[1] + d[0] * side * (w + gap))))
    pts.sort()
    return [p for _, p in pts]

def spaced(pts, step):
    out, left = [], 0.0
    for a, b in zip(pts, pts[1:]):
        L = math.dist(a, b)
        if L < 0.01:
            continue
        d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        while left < L:
            out.append(((a[0] + d[0] * left, a[1] + d[1] * left), d))
            left += step
        left -= L
    return out

@counted
def swing_gate(m, A, B, tile):
    """Long cream railed gate with a round red disc, from its post at A to its tip at B."""
    L = math.dist(A, B)
    d = ((B[0] - A[0]) / L, (B[1] - A[1]) / L)
    k = max(2, round(L / 1.2))
    for i in range(k + 1):
        ok((A[0] + d[0] * L * i / k, A[1] + d[1] * L * i / k), "swing gate", dict(road=0.45))
    g0, g1 = ground(*A), ground(*B)
    y = max(g0, g1)
    C = "#e9e4d3"
    P3 = lambda t, h: (A[0] + d[0] * L * t, y + h, A[1] + d[1] * L * t)
    for h in (0.3, 0.62, 0.94, 1.38):
        m.beam("paint", C, P3(0, h), P3(1, h), 0.09 if h in (0.3, 1.38) else 0.055, h in (0.3, 0.94, 1.38))
    for i in range(k + 1):
        m.beam("paint", C, P3(i / k, 0.3), P3(i / k, 1.38), 0.07)
    m.beam("paint", C, P3(0, 1.38), P3(0.5, 0.3), 0.055)
    m.beam("paint", C, P3(0.5, 0.3), P3(1, 1.38), 0.055)
    n = (-d[1], d[0])
    for s in (-1, 1):
        c = P3(0.52, 1.02)
        for r, col, o in ((0.52, "#f3f2ec", 0.06), (0.44, "#c4262b", 0.075)):
            ring = [(math.cos(math.tau * i / 16) * r, math.sin(math.tau * i / 16) * r) for i in range(16)]
            m.face("paint", col, [(c[0] + d[0] * a * s + n[0] * o * s, c[1] + b, c[2] + d[1] * a * s + n[1] * o * s) for a, b in ring], n=(n[0] * s, 0, n[1] * s))
    RINGS.append([tile, y - 0.3, y + 1.4, A, B])

def crash_barrier(m, line, tile):
    S = [p for p in spaced(line, 3.2)]
    n = 0
    good = lambda p: clear(p, ("road",))["road"] > 0.7 and clear(p, ("foot",))["foot"] > 0.4
    for (p, d), (q, _) in zip(S, S[1:]):
        if not (good(p) and good(q)):
            continue
        g0, g1 = ground(*p), ground(*q)
        m.box("paint", "#8a9195", p, d, 0.12, 0.12, g0 - 0.4, g0 + 0.72, far=False)
        for a, b in ((0.42, 0.56), (0.6, 0.74)):
            m.beam("paint", "#aab0b1", (p[0], g0 + (a + b) / 2, p[1]), (q[0], g1 + (a + b) / 2, q[1]), 0.14, a > 0.5)
        HEIGHTS.append(("crash barrier post", p[0], p[1], g0, "%.1f" % g0))
        RINGS.append([tile, min(g0, g1) - 0.3, max(g0, g1) + 0.8, p, q])
        n += 1
    return n

def port_road(m, tile):
    """The second crossing, on the port road: full lifting barriers, up. Then the timber fence and the yellow blocks."""
    C, b0 = (10965.1, -5756.0), 40.0
    d, s = unit(b0), unit(b0 + 90)                          # along the road towards the junction, and to its right
    at = lambda u, v: (C[0] + d[0] * u + s[0] * v, C[1] + d[1] * u + s[1] * v)
    for u in (-6.6, 6.6):
        for v in (-1, 1):
            p = at(u, v * 4.75)
            gy = ok(p, "barrier machine", dict(road=0.8, rail=1.0), 0.0)
            for i in range(4):                              # boxed machine in red and white
                m.box("paint", "#c4262b" if i % 2 else "#f1f0ea", p, d, 0.95, 0.75, gy - 0.3 + i * 0.4, gy + 0.1 + i * 0.4, top=i == 3)
            q0 = (p[0] - s[0] * v * 0.45, p[1] - s[1] * v * 0.45)
            for i in range(9):                              # arm standing up, leaning a little over the verge
                f0, f1 = i * 0.5, (i + 1) * 0.5
                pt = lambda f: (q0[0] + s[0] * v * f * 0.05, gy + 1.1 + f, q0[1] + s[1] * v * f * 0.05)
                m.beam("paint", "#c4262b" if i % 2 else "#f1f0ea", pt(f0), pt(f1), 0.13, True)
            RINGS.append([tile, gy - .3, gy + 1.4, (p[0] - d[0] * .5, p[1] - d[1] * .5), (p[0] + d[0] * .5, p[1] + d[1] * .5)])
    for u in (-9.6, 9.6):
        for v in (-1, 1):
            wigwag(m, *at(u, v * 4.7), b0 if u > 0 else b0 + 180, tile)
    p = at(13.4, -5.2)                                      # white instruction board with two warning triangles
    gy = ok(p, "crossing instruction board", r=0.6)
    for k in (-0.5, 0.5):
        m.cyl("paint", "#8a9195", (p[0] + s[0] * k, p[1] + s[1] * k), gy - 0.4, gy + 2.6, 0.045, n=6)
    Q = plate(m, (p[0] + d[0] * 0.07, p[1] + d[1] * 0.07), b0, 1.25, 1.5, gy + 1.1, "#f3f3ef", border="#1c1d1f")
    for k in (-0.29, 0.29):
        flat(m, Q, "#c4262b", [(k - 0.27, 0.92), (k + 0.27, 0.92), (k, 1.38)], gy + 1.1)
        flat(m, Q, "#f3f3ef", [(k - 0.16, 0.98), (k + 0.16, 0.98), (k, 1.26)], gy + 1.1, 0.036)
    for k, t in enumerate(("Large or slow vehicles", "phone before crossing")):
        SIGNS.append((tile, t, *Q(0, 0, gy + 1.75 - k * 0.22, 0.05), *d, 0.08, "#1c1d1f", 1.1))
    p = at(17.5, 5.6)                                       # direction boards one above the other
    gy = ok(p, "stacked direction boards", r=0.9)
    for k in (-0.8, 0.8):
        m.cyl("paint", "#8a9195", (p[0] + s[0] * k, p[1] + s[1] * k), gy - 0.4, gy + 2.9, 0.05, n=6)
    for k, t in enumerate(("Port", "Power station", "Visitors")):
        Q = plate(m, (p[0] + d[0] * 0.08, p[1] + d[1] * 0.08), b0, 2.0, 0.5, gy + 2.3 - k * 0.6, "#f3f3ef", border="#1c1d1f")
        SIGNS.append((tile, t, *Q(-0.15, 0, gy + 2.55 - k * 0.6, 0.05), *d, 0.17, "#1c1d1f", 1.4))
        flat(m, Q, "#1c1d1f", [(0.72, 0.16), (0.88, 0.16), (0.8, 0.36)], gy + 2.3 - k * 0.6)
    # low timber fence of slanting boards, set in panels with the slant reversed from one to the next
    way = [q for k, w, q, g in ways if k == "road" and g.get("highway") == "unclassified" and any(math.dist(p, (10905.5, -5688.9)) < 1 for p in q) and any(p[1] < -5750 for p in q)]
    S = spaced(beside(way, (10877.0, -5640.0), (10930.0, -5714.0), 1, 1.8), 2.4)
    n = 0
    for i, ((p, e), (q, _)) in enumerate(zip(S, S[1:])):
        if min(clear(p, ("road",))["road"], clear(q, ("road",))["road"]) < 1.3 or min(clear(p, ("rail",))["rail"], clear(q, ("rail",))["rail"]) < 2:
            continue
        L = math.dist(p, q)
        e = ((q[0] - p[0]) / L, (q[1] - p[1]) / L)
        o = (-e[1], e[0])
        gy = min(ground(*p), ground(*q))
        mid = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        m.box("paint", "#94826a", mid, e, L, 0.04, gy, gy + 1.2)
        for x in (p, q):
            m.box("paint", "#7c6c58", x, e, 0.12, 0.12, gy - 0.3, gy + 1.28, far=False)
        for k in range(8):
            a, w = (k - 0.9) * L / 7, L / 14
            sl = 1.0 if i % 2 else -1.0
            z = [(a, 0.08), (a + w, 0.08), (a + w + sl * 0.7, 1.12), (a + sl * 0.7, 1.12)] if sl > 0 else [(a + 0.7, 0.08), (a + w + 0.7, 0.08), (a + w, 1.12), (a, 1.12)]
            if min(u for u, _ in z) < 0 or max(u for u, _ in z) > L:
                continue
            for f in (-1, 1):
                pts = [(p[0] + e[0] * u + o[0] * 0.035 * f, gy + v, p[1] + e[1] * u + o[1] * 0.035 * f) for u, v in z]
                m.face("paint", "#c2b095", pts if f > 0 else pts[::-1], False, n=(o[0] * f, 0, o[1] * f))
        RINGS.append([tile, gy - .3, gy + 1.25, p, q])
        HEIGHTS.append(("timber panel", mid[0], mid[1], gy, "%.1f" % gy))
        n += 1
    v = spaced(beside(way, (10877.0, -5640.0), (10930.0, -5714.0), -1, 1.4), 2.0)
    if v:                                                   # 20 mph, for drivers going down to the port
        p, e = min(v, key=lambda t: math.dist(t[0], (10893.0, -5676.0)))
        roundel(m, p, math.degrees(math.atan2(e[0], -e[1])) % 360, "20", tile)
    # big yellow concrete blocks edging the wide tarmac at the port entrance
    k = 0
    for side in (-1, 1):
        for p, e in spaced(beside(way, (10870.0, -5609.0), (10884.0, -5657.0), side, 2.4), 2.3):
            c = clear(p)
            if c["road"] < 1.7 or c["rail"] < 2 or any(inside(p, r) for _, _, r in blds):
                continue
            gy = ground(*p)
            m.box("conc", "#d9b52a", p, e, 1.5, 0.75, gy - 0.2, gy + 0.75)
            m.box("conc", "#d9b52a", p, e, 0.9, 0.4, gy + 0.75, gy + 0.85, far=False)
            HEIGHTS.append(("yellow block", p[0], p[1], gy, "%.1f" % gy))
            RINGS.append([tile, gy - .3, gy + .8, (p[0] - e[0] * .75, p[1] - e[1] * .75), (p[0] + e[0] * .75, p[1] + e[1] * .75)])
            k += 1
    print("port road: timber panels %d, yellow blocks %d" % (n, k))

def triangle(m, p, q, y, r, down=False):
    """Red-edged white triangle on the front of a post, facing q."""
    u = (q[1], -q[0])
    for k, col, o in ((r, "#c4262b", 0.07), (r * 0.66, "#f3f3ef", 0.085)):
        t = [(math.cos(math.radians(a + (180 if down else 0))) * k, math.sin(math.radians(a + (180 if down else 0))) * k) for a in (90, 210, 330)]
        m.face("paint", col, [(p[0] + u[0] * a + q[0] * o, y + b, p[1] + u[1] * a + q[1] * o) for a, b in t], n=(q[0], 0, q[1]))
        if k == r:
            m.face("paint", "#8b9194", [(p[0] + u[0] * a + q[0] * 0.05, y + b, p[1] + u[1] * a + q[1] * 0.05) for a, b in t[::-1]], n=(-q[0], 0, -q[1]))

@counted
def roundel(m, p, face, text, tile, h=2.5):
    """Speed-limit disc on a grey post."""
    gy = ok(p, "speed-limit sign", dict(road=0.8, foot=0.0))
    q = unit(face)
    u = (q[1], -q[0])
    m.cyl("paint", "#8a9195", p, gy - 0.4, gy + h + 0.35, 0.045, n=6)
    for r0, col, o, s in ((0.3, "#c4262b", 0.07, 1), (0.23, "#f3f3ef", 0.08, 1), (0.3, "#8b9194", 0.05, -1)):
        ring = [(math.cos(math.tau * i / 14) * r0, math.sin(math.tau * i / 14) * r0) for i in range(14)][::s]
        m.face("paint", col, [(p[0] + u[0] * a + q[0] * o, gy + h + b, p[1] + u[1] * a + q[1] * o) for a, b in ring], n=(q[0] * s, 0, q[1] * s))
    SIGNS.append((tile, text, p[0] + q[0] * 0.1, gy + h, p[1] + q[1] * 0.1, q[0], q[1], 0.2, "#17191b", 0.4))

def terminal_gate(m, tile):
    """Mouth of the gas terminal road, and the bent-top fence along the north side of the B2001."""
    O = (11431.0, -6363.2)
    d = (-0.787, -0.617)                                    # up the terminal road
    s = (-d[1], d[0])
    at = lambda u, v: (O[0] + d[0] * u + s[0] * v, O[1] + d[1] * u + s[1] * v)
    brg = lambda v: math.degrees(math.atan2(v[0], -v[1]))
    out = brg((-d[0], -d[1]))
    n = 0
    for a, b in (((11090.0, -5925.0), (11425.0, -6356.0)), ((11425.0, -6356.0), (11560.0, -6532.0))):
        for side in (-1, 1):                                # the north-west side is the one nearer the works
            L = beside("B2001", a, b, side, 3.2)
            if L and sum(p[0] * d[0] + p[1] * d[1] for p in L) / len(L) > ((a[0] + b[0]) * d[0] + (a[1] + b[1]) * d[1]) / 2:
                n += fence(SIDE, L, None, 1.8)
    for v in (-1, 1):                                       # steel gates standing open, red and white kerb posts
        A, B = at(46, v * 3.7), at(50.5, v * 3.8)
        gy = ok(A, "terminal gate", dict(road=0.9))
        e = ((B[0] - A[0]) / math.dist(A, B), (B[1] - A[1]) / math.dist(A, B))
        for p in (A, B):
            m.box("paint", "#8a9195", p, e, 0.14, 0.14, gy - 0.4, gy + 2.3)
        for h in (0.15, 1.15, 2.2):
            m.beam("paint", "#8a9195", (A[0], gy + h, A[1]), (B[0], gy + h, B[1]), 0.08, True)
        m.face("fence", "#8d9493", [(A[0], gy + .15, A[1]), (B[0], gy + .15, B[1]), (B[0], gy + 2.2, B[1]), (A[0], gy + 2.2, A[1])], False)
        RINGS.append([tile, gy - .3, gy + 2.2, A, B])
        for u in (36, 39, 42):
            p = at(u, v * 3.7)
            gy = ok(p, "red and white post", dict(road=0.9))
            for k in range(4):
                m.box("paint", "#c4262b" if k % 2 else "#f1f0ea", p, d, 0.13, 0.13, gy - 0.2 + k * 0.3, gy + 0.1 + k * 0.3, top=k == 3)
    for v, col, ink, lines in ((-7.5, "#f3f3ef", "#23364a", ("GAS TERMINAL", "Visitors report to gate")), (7.5, "#2458a0", "#f3f3ef", ("DELIVERIES", "Stop at the gate"))):
        p = at(12.0, v)
        f = (out + (18 if v < 0 else -18)) % 360
        q = unit(f)
        gy = ok(p, "site board", r=1.3)
        for k in (-1.1, 1.1):
            m.box("paint", "#dfe1de", (p[0] + q[1] * k, p[1] - q[0] * k), q, 0.1, 0.1, gy - 0.4, gy + 2.5)
        Q = plate(m, (p[0] + q[0] * 0.09, p[1] + q[1] * 0.09), f, 2.6, 1.5, gy + 0.9, col, border="#39536b")
        SIGNS.append((tile, lines[0], *Q(0, 0, gy + 1.85, 0.05), *q, 0.24, ink, 2.2))
        SIGNS.append((tile, lines[1], *Q(0, 0, gy + 1.35, 0.05), *q, 0.12, ink, 2.1))
    p = at(8.0, 3.6)                                        # STOP sign for drivers coming out
    q = d
    gy = ok(p, "stop sign", dict(road=0.9))
    m.cyl("paint", "#8a9195", p, gy - 0.4, gy + 2.9, 0.045, n=6)
    for r, col, o in ((0.42, "#f3f3ef", 0.07), (0.38, "#c4262b", 0.085)):
        ring = [(math.cos(math.tau * (i + 0.5) / 8) * r, math.sin(math.tau * (i + 0.5) / 8) * r) for i in range(8)]
        u = (q[1], -q[0])
        m.face("paint", col, [(p[0] + u[0] * a + q[0] * o, gy + 2.45 + b, p[1] + u[1] * a + q[1] * o) for a, b in ring], n=(q[0], 0, q[1]))
    SIGNS.append((tile, "STOP", p[0] + q[0] * 0.1, gy + 2.45, p[1] + q[1] * 0.1, q[0], q[1], 0.24, "#f3f3ef", 0.62))
    p = at(7.0, -3.7)                                       # give-way sign on the other side of the mouth
    gy = ok(p, "give-way sign", dict(road=0.9))
    m.cyl("paint", "#8a9195", p, gy - 0.4, gy + 2.8, 0.045, n=6)
    triangle(m, p, d, gy + 2.45, 0.5, True)
    for v in (-4.0, 4.0):
        roundel(m, at(22.0, v), out, "13", tile)
    p = at(-9.0, -14.0)                                     # south side: a tall lamp, and a mast with cameras
    lamp(m, *p, brg(d), tile, 9.0, 1.4)
    p = at(-9.6, 10.0)
    gy = ok(p, "camera mast")
    m.cyl("paint", "#8a9195", p, gy - 0.4, gy + 7.0, 0.11, 0.08, 8)
    for a in (30, 200):
        q = unit(a)
        m.box("paint", "#e4e6e4", (p[0] + q[0] * 0.35, p[1] + q[1] * 0.35), q, 0.5, 0.18, gy + 6.6, gy + 6.8, bottom=True, far=False)
    RINGS.append([tile, gy - .5, gy + 3, (p[0] - .12, p[1]), (p[0] + .12, p[1])])
    print("terminal fence bays", n)

def ps_road():
    """Power Station Road: brown four-rail timber fence both sides, dark trees close behind it."""
    way = [q for k, w, q, g in ways if g.get("name") == "Power Station Road" and any(-6990 < p[1] < -6760 for p in q)]
    n = 0
    for side in (-1, 1):
        S = spaced(beside(way, (12440.0, -7029.0), (12800.0, -6756.0), side, 2.2), 2.6)
        for (p, d), (q, _) in zip(S, S[1:]):
            if min(clear(x, ("road", "foot"))[k] for x in (p, q) for k in ("road", "foot")) < 0.7 or math.dist(p, q) > 3:
                continue
            g0, g1 = ground(*p), ground(*q)
            t, m = SIDE.tile(p), SIDE(p)
            HEIGHTS.append(("four-rail fence post", p[0], p[1], g0, "%.1f" % g0))
            m.box("paint", "#6b543d", p, d, 0.12, 0.12, g0 - 0.4, g0 + 1.3, far=False)
            for h in (0.3, 0.6, 0.9, 1.2):
                m.beam("paint", "#7a6147", (p[0], g0 + h, p[1]), (q[0], g1 + h, q[1]), 0.08, h in (0.6, 1.2))
            RINGS.append([t, min(g0, g1) - .3, max(g0, g1) + 1.25, p, q])
            n += 1
        rnd = random.Random(77 + side)
        for p, d in spaced(beside(way, (12440.0, -7029.0), (12800.0, -6756.0), side, 5.6), 2.3):
            p = (p[0] + rnd.random() * 1.2 - .6, p[1] + rnd.random() * 1.2 - .6)
            c = clear(p)
            if c["road"] < 4 or c["foot"] < 2.5 or any(abs(r[0][0] - p[0]) < 120 and (inside(p, r) or min(segd(p, r[i - 1], r[i]) for i in range(len(r))) < 4) for _, _, r in blds):
                continue
            HEDGE.append((rnd.choice(("poplar", "thorn", "thorn", "bush")), p[0], ground(*p) - 0.15, p[1], 5.0 + rnd.random() * 1.2, rnd.random()))
    print("Power Station Road rails", n)

def roadside():
    """Fence, hedges and trees beside the B2001 where the survey saw them. Each row: from, to, side (+1 is the south or
    east side), gap from the road edge, step, kind, lowest, highest."""
    n = fence(SIDE, beside("B2001", (10508.0, -6143.0), (10690.0, -6006.0), -1, 3.0), None, 1.8)
    print("north fence between crossing and junction, bays", n)
    W = [("dense hedge", (10472, -6166), (10700, -5999), 1, ((2.4, 1.05, "bush", 1.9, 2.4), (3.5, 1.15, "bush", 2.0, 2.6))),
         ("poplars behind the north fence", (10510, -6141), (10600, -6070), -1, ((7.0, 9.0, "poplar", 9.0, 13.0), (5.2, 3.0, "bush", 1.6, 2.6))),
         ("thin thorn hedge", (10702, -5998), (10935, -5889), 1, ((2.6, 1.35, "bush", 1.5, 2.2), (3.6, 9.0, "thorn", 2.8, 4.2))),
         ("trees behind the fence", (11064, -5914), (11412, -6340), -1, ((4.7, 1.8, "bush", 2.2, 3.4), (6.6, 3.0, "thorn", 6.0, 8.0), (9.2, 3.2, "thorn", 6.5, 9.0), (12.4, 4.2, "thorn", 6.5, 9.0))),
         ("scrub by the terminal road", (11330, -6236), (11570, -6470), 1, ((3.4, 1.5, "bush", 3.0, 3.9), (5.2, 1.6, "bush", 3.6, 4.4))),
         ("ivy hedge and poplars", (11600, -6508), (11905, -6830), 1, ((2.6, 1.0, "bush", 2.3, 2.7), (3.8, 1.1, "bush", 2.4, 2.8), (7.0, 2.5, "poplar", 8.0, 11.0), (9.8, 2.9, "poplar", 8.5, 12.0))),
         ("scrubby trees, south", (11905, -6830), (12085, -6950), 1, ((3.4, 1.9, "bush", 1.8, 3.2), (5.6, 3.6, "thorn", 4.0, 6.0))),
         ("scrubby trees, north", (11880, -6800), (12085, -6950), -1, ((3.8, 1.9, "bush", 1.8, 3.2), (6.0, 3.6, "thorn", 4.0, 6.0))),
         ("bramble hedge and thin trees", (12085, -6950), (12330, -7050), 1, ((2.8, 1.1, "bush", 1.7, 2.4), (4.4, 5.0, "thorn", 6.0, 8.0)))]
    rs = [r for _, _, r in blds]
    for what, a, b, side, rows in W:
        rnd, n = random.Random(len(what) * 31 + a[0]), 0
        for gap, step, kind, h0, h1 in rows:
            tall = kind != "bush"
            for p, d in spaced(beside("B2001", a, b, side, gap), step):
                p = (p[0] + (rnd.random() - .5) * step * 0.5, p[1] + (rnd.random() - .5) * (1.6 if tall else 0.5))
                c = clear(p)
                if c["road"] < (4.2 if tall else 2.0) or c["rail"] < 3.6 or c["foot"] < (2.0 if tall else 1.3) or any(math.dist(p, q) < (6.5 if tall else 4.0) for q in KEEP + [o[1] for o in PROPS]):
                    continue
                if any(abs(r[0][0] - p[0]) < 160 and abs(r[0][1] - p[1]) < 160 and (inside(p, r) or min(segd(p, r[i - 1], r[i]) for i in range(len(r))) < 3) for r in rs):
                    continue
                HEDGE.append((kind, p[0], ground(*p) - 0.15, p[1], h0 + (h1 - h0) * rnd.random(), rnd.random()))
                n += 1
        print("planting:", what, n)
    # side-road warning triangle on the open north side
    v = spaced(beside("B2001", (11700.0, -6640.0), (11800.0, -6760.0), -1, 1.5), 2.0)
    p, e = min(v, key=lambda t: math.dist(t[0], (11738.0, -6702.0)))
    gy = ok(p, "side-road warning sign", dict(road=0.9))
    m = SIDE(p)
    m.cyl("paint", "#8a9195", p, gy - 0.4, gy + 2.8, 0.045, n=6)
    triangle(m, p, e, gy + 2.45, 0.5)

def cranes(m, tile):
    """Four dark blue ship-to-shore cranes on the quay, booms up."""
    B, B2 = "#24405f", "#1d344e"
    for cx in (10781.0, 10846.0, 10891.0, 10936.0):
        W = 11.0
        zf = next(z for z in (-4821.8, -4824.0) if min(clear((cx + a, z), ("road",))["road"] for a in (-W, W)) > 0.9)
        zb = max(range(-4856, -4833), key=lambda z: (min(clear((cx + a, z), ("road",))["road"] for a in (-W, W)) > 1.0, -z))
        gy = ground(cx, -4830)
        for a in (-W, W):
            for z in (zf, zb):
                ok((cx + a, z), "crane leg", dict(road=0.5))
                m.beam("crane", B, (cx + a, gy - 0.5, z), (cx + a * 0.8, gy + 41, z), 1.5, True)
                m.box("paint", "#d8b62c", (cx + a, z), (1, 0), 2.6, 1.2, gy - 0.2, gy + 1.1)
                RINGS.append([tile, gy - .5, gy + 12, (cx + a - .75, z), (cx + a + .75, z)])
            x1, x2 = cx + a * 0.95, cx + a * 0.8
            m.beam("crane", B, (x1, gy + 14, zf), (x1, gy + 14, zb), 1.2, True)
            m.beam("crane", B, (x2, gy + 40, zf), (x2, gy + 40, zb), 1.3, True)
            m.beam("crane", B, (x1, gy + 14, zb), (x2, gy + 40, zf), 0.8, True)
            m.beam("crane", B, (x2, gy + 40, zf), (cx + a * 0.35, gy + 66, zf - 3), 1.1, True)
            m.beam("crane", B, (cx + a * 0.35, gy + 66, zf - 3), (x2, gy + 40, zb), 0.7, True)
            m.beam("crane", B2, (cx + a * 0.27, gy + 42, zf + 3), (cx + a * 0.27, gy + 42, zb - 14), 1.3, True)       # rear girder
            m.beam("crane", B2, (cx + a * 0.27, gy + 42, zf + 3), (cx + a * 0.27, gy + 94, zf + 12), 1.2, True)       # boom, up
            m.beam("crane", B, (cx + a * 0.35, gy + 66, zf - 3), (cx + a * 0.27, gy + 76, zf + 9), 0.35, True)
        for z in (zf, zb):
            m.beam("crane", B, (cx - W * 0.95, gy + 14, z), (cx + W * 0.95, gy + 14, z), 1.2, True)
            m.beam("crane", B, (cx - W * 0.8, gy + 40, z), (cx + W * 0.8, gy + 40, z), 1.2, True)
        m.beam("crane", B, (cx - W * 0.35, gy + 66, zf - 3), (cx + W * 0.35, gy + 66, zf - 3), 0.9, True)
        for i in range(9):                                  # rungs across the boom
            t = (i + 0.6) / 9
            m.beam("crane", B2, (cx - W * 0.27, gy + 42 + 52 * t, zf + 3 + 9 * t), (cx + W * 0.27, gy + 42 + 52 * t, zf + 3 + 9 * t), 0.5, i % 2 == 0)
        m.box("crane", "#3a5069", (cx, zb - 6), (1, 0), 8.0, 11.0, gy + 42.6, gy + 47.5, bottom=True)
        m.box("paint", "#c9cdce", (cx, zf - 6), (1, 0), 2.4, 3.0, gy + 38.4, gy + 41.0, bottom=True, far=False)
        m.box("glass", "#20282e", (cx, zf - 4.45), (1, 0), 2.2, 0.06, gy + 38.6, gy + 40.4, bottom=True, far=False)
        print("crane at %.0f: legs z %.1f and %d, ground %.1f" % (cx, zf, zb, gy))

def chp_stacks(m, tile):
    """Three slim stacks, one to a unit, and the one broad dark stack east of the main hall."""
    rs = [r for _, _, r in blds if abs(r[0][0] - 12500) < 400 and abs(r[0][1] + 5900) < 350]
    gap = lambda p: -1 if any(inside(p, r) for r in rs) else min([segd(p, r[i - 1], r[i]) for r in rs for i in range(len(r))])
    done = []
    for unit_c in ((12286.0, -5849.4), (12318.2, -5890.0), (12348.3, -5931.2)):
        best = None
        for i in range(-34, 35, 2):
            for j in range(-34, 35, 2):
                p = (unit_c[0] + i, unit_c[1] + j)
                if gap(p) > 2.6 and clear(p, ("road",))["road"] > 3 and all(math.dist(p, q) > 12 for q in done):
                    w = math.dist(p, unit_c) + 0.5 * math.dist(p, (12334, -5920))
                    if best is None or w < best[0]:
                        best = (w, p)
        done.append(best[1])
        stack(m, tile, best[1], ground(*best[1]), 80.0, 1.7, "#6f767a", "#4b5054", 12, plain=True)
    c = (12720.0, -5920.0)
    print("CHP slim stacks", done, "broad", c, "gap to buildings %.1f" % gap(c), clear(c))
    stack(m, tile, c, ground(*c), 60.0, 6.0, "#5d554d", "#514a43", 20, plain=True)

def port_junction(m, tile):
    # tall bent-arm lamps along the outside of the bend and at the mouth of the side road
    for x, z, f in ((10905.0, -5851.0, 10), (10938.0, -5843.9, 3), (10968.6, -5843.2, 40), (11004.5, -5849.4, 345), (11036.0, -5865.5, 325), (11065.0, -5886.0, 318),
                    (10975.3, -5806.5, 95), (10872.0, -5865.0, 20), (10838.0, -5887.0, 30)):
        lamp(m, x, z, f, tile if x < 11000 else "11_-6")
    # lorry sign: which way for the port, facing drivers from the west
    x, z = 10947.0, -5844.0
    gy = ok((x, z), "lorry sign", r=0.9)
    f = 276
    for s in (-0.7, 0.7):
        q = unit(f)
        m.cyl("paint", "#8a9195", (x + q[1] * s, z - q[0] * s), gy - 0.4, gy + 3.15, 0.05, n=6)
    Q = plate(m, (x + unit(f)[0] * 0.08, z + unit(f)[1] * 0.08), f, 2.3, 1.25, gy + 1.9, "#17191b", border="#f1f1ec")
    y = gy + 1.9
    W = "#f4f4f0"
    flat(m, Q, W, [(-0.95, 0.42), (-0.12, 0.42), (-0.12, 0.95), (-0.95, 0.95)], y)
    flat(m, Q, W, [(-0.07, 0.42), (0.28, 0.42), (0.28, 0.66), (0.17, 0.84), (-0.07, 0.84)], y)
    for a in (-0.78, -0.55, 0.12):
        flat(m, Q, W, [(a + 0.09 * math.cos(math.tau * i / 8), 0.36 + 0.09 * math.sin(math.tau * i / 8)) for i in range(8)], y)
    flat(m, Q, W, [(0.45, 0.58), (0.78, 0.58), (0.78, 0.7), (0.45, 0.7)], y)
    flat(m, Q, W, [(0.76, 0.46), (1.0, 0.64), (0.76, 0.82)], y)
    SIGNS.append((tile, "Port", *Q(0.0, 0, y + 0.17, 0.05), *unit(f), 0.17, "#f4f4f0", 1.0))
    # white name boards either side of the side road: trade words only
    for x, z, f, lines in ((10971.5, -5833.5, 350, ("PORT", "Lorries report to gate")), (10990.8, -5836.0, 345, ("POWER STATION", "Visitors report to gate"))):
        t = tile
        gy = ok((x, z), "white name board", r=1.4)
        q = unit(f)
        for s in (-1.15, 1.15):
            m.box("paint", "#dfe1de", (x + q[1] * s, z - q[0] * s), unit(f), 0.1, 0.1, gy - 0.4, gy + 2.35)
        Q = plate(m, (x + q[0] * 0.09, z + q[1] * 0.09), f, 2.7, 1.35, gy + 0.95, "#f3f3ef", border="#39536b")
        SIGNS.append((t, lines[0], *Q(0, 0, gy + 1.8, 0.05), *q, 0.26, "#23364a", 2.3))
        SIGNS.append((t, lines[1], *Q(0, 0, gy + 1.3, 0.05), *q, 0.12, "#23364a", 2.2))
    # black and white chevron block on the grass outside the bend
    x, z, f = 11000.3, -5848.4, 286
    gy = ok((x, z), "chevron block", r=1.0)
    Q = plate(m, (x, z), f, 2.4, 0.75, gy + 0.55, "#141516", border=None)
    for i in range(3):
        a = -0.95 + i * 0.75                                # pointing left: the road bends to the left
        flat(m, Q, "#f3f3ef", [(a, 0.375), (a + 0.36, 0.72), (a + 0.6, 0.72), (a + 0.24, 0.375)], gy + 0.55)
        flat(m, Q, "#f3f3ef", [(a, 0.375), (a + 0.24, 0.375), (a + 0.6, 0.03), (a + 0.36, 0.03)], gy + 0.55)
    q = unit(f)
    for s in (-0.9, 0.9):
        m.box("paint", "#8a9195", (x + q[1] * s - q[0] * 0.06, z - q[0] * s - q[1] * 0.06), q, 0.07, 0.07, gy - 0.4, gy + 1.25)
    fingerpost(m, 10966.0, -5858.6, (95, 283), tile)
    # keep a rail beside the side road where it nears the railway: none was seen, so none is built

if __name__ == "__main__":
    build_all()
    power_station(GROUPS[("11_-6", (0, 1))], "11_-6")
    X = Mesh(P + "_crossing", 10396, -6190)
    crossing(X, "10_-7")
    J = Mesh(P + "_junction", 10965, -5850)
    port_junction(J, "10_-6")
    more = []
    for name, key, o, fn in (("portroad", "10_-6", (10920, -5690), port_road), ("terminal", "11_-7", (11410, -6380), terminal_gate),
                             ("cranes", "10_-5", (10860, -4835), cranes), ("chpstacks", "12_-6", (12500, -5900), chp_stacks)):
        M = Mesh(P + "_" + name, *o)
        fn(M, key)
        more.append((key, M))
    ps_road()
    roadside()
    more += [(SIDE.tile(m.o), m) for _, m in sorted(SIDE.d.items())]
    models = []
    for key, m in more:
        m.write(); m.write(True)
        models.append((key, m))
    for (key, q), m in sorted(GROUPS.items()):
        m.write(); m.write(True)
        models.append((key, m))
    X.write(); X.write(True); J.write(); J.write(True)
    pop, bush, thorn = plants()
    pop.write(); bush.write(); thorn.write()
    belts = tree_belts() + HEDGE
    for n, m in models + [("10_-7", X), ("10_-6", J), ("", pop), ("", bush), ("", thorn)]:
        print("%-34s near %6d far %6d" % (m.name, m.tris(), m.tris(True)))
    print("most triangles in one prop:", COUNT, "crane", more[3][1].tris() // 4)
    big = sorted(REPORT, key=lambda r: -r[3])
    print("buildings %d, largest %s" % (len(REPORT), [(r[0], r[1], r[2], r[3]) for r in big[:4]]))
    print("belts:", {k: sum(t[0] == k for t in belts) for k in ("poplar", "thorn", "bush")})
    HEIGHTS.extend(("plant, " + t[0], t[1], t[3], t[2], "%.1f less 0.15" % ground(t[1], t[3])) for t in belts)
    print("props %d, too close to a way: %s" % (len(PROPS), BAD))
    # a first point shared with a building that is not replaced would hide that one too
    mine = {p for _, p in SKIP}
    for key, g, ring in blds:
        c = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
        if not scope(*c) and any(math.dist(ring[0], p) < 1.5 for p in mine):
            print("SKIP would also hide", key, ring[0], g)
    worst = []
    for r in RINGS:
        pts = r[3:]
        for a, b in zip(pts, pts[1:]):
            k = max(1, int(math.dist(a, b) / 0.7))
            for i in range(k + 1):
                p = (a[0] + (b[0] - a[0]) * i / k, a[1] + (b[1] - a[1]) * i / k)
                c = clear(p, ("road",) if len(r) > 7 or math.dist(a, b) > 5 else ("road", "foot"))
                for kind, d in c.items():
                    if d < (0.3 if kind == "road" else 0.0):
                        worst.append((kind, round(d, 2), tuple(round(v, 1) for v in p)))
    seen = {}
    for w in sorted(worst, key=lambda w: w[1]):
        seen.setdefault((w[0], round(w[2][0] / 15), round(w[2][1] / 15)), w)
    print("walls nearer than 0.3 m to a road edge or on a path: %d places %s" % (len(seen), list(seen.values())[:25]))
    print("outlines drawn in to clear a road:", TRIMMED)
    # ---- the script
    f1 = lambda v: ("%.2f" % v).rstrip("0").rstrip(".")
    out = open(os.path.join(HERE, P + ".gd.in"), encoding="utf8").read()
    sk = ["Vector2(%s, %s)" % (f1(p[0]), f1(p[1])) for _, p in SKIP]
    out = out.replace("@SKIP@", "\n".join("\t" + ", ".join(sk[i:i + 6]) + "," for i in range(0, len(sk), 6)))
    tl = []
    for key in sorted({k for k, _ in models}):
        tl.append('\t"%s": [%s],' % (key, ", ".join('["%s", %d, %d, %d]' % (m.name, m.o[0], m.o[1], 6000 if m.name.endswith(("b11_6a", "b11_6c", "cranes", "chpstacks")) else 700 if "_side_" in m.name or m.name.endswith(("portroad", "terminal")) else 3500) for k, m in models if k == key)))
    out = out.replace("@MODELS@", "\n".join(tl))
    rg = {}
    for r in RINGS:
        rg.setdefault(r[0], []).append("[" + ", ".join([f1(r[1]), f1(r[2])] + [f1(v) for p in r[3:] for v in p]) + "]")
    out = out.replace("@RINGS@", "\n".join('\t"%s": [\n%s\n\t],' % (k, "\n".join("\t\t" + ", ".join(v[i:i + 4]) + "," for i in range(0, len(v), 4))) for k, v in sorted(rg.items())))
    tk = {}
    for t in belts:
        tk.setdefault("%d_%d" % (math.floor(t[1] / 1000), math.floor(t[3] / 1000)), []).append(t)
    out = out.replace("@BELTS@", "\n".join('\t"%s": [%s],' % (k, ", ".join("%d, %s, %s, %s, %s, %s" % (("bush", "poplar", "thorn").index(t[0]), f1(t[1]), f1(t[2]), f1(t[3]), f1(t[4]), f1(t[5])) for t in v)) for k, v in sorted(tk.items())))
    out = out.replace("@LAMPS@", "\n".join('\t["%s", Vector3(%s, %s, %s), Vector2(%s, %s)],' % (l[0], *[f1(v) for v in l[1:4]], *["%.3f" % v for v in l[4:]]) for l in LAMPS))
    out = out.replace("@SIGNS@", "\n".join('\t["%s", "%s", %s, "%s", %s],' % (s[0], s[1], ", ".join("%.3f" % v for v in s[2:8]), s[8], f1(s[9])) for s in SIGNS))
    with open(os.path.join(ROOT, "scripts", P + ".gd"), "w", encoding="utf8", newline="\n") as f:
        f.write(out)
    json.dump(dict(what=WHAT, report=REPORT, props=PROPS, heights=HEIGHTS), open(os.path.join(HERE, P + ".json"), "w"), indent=0)
