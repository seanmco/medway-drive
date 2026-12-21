# Former Gillingham Municipal Buildings (1937, now Charing House), Canterbury Street, Gillingham:
# neo-Georgian red-brown brick on a Portland stone plinth, two storeys of tall white six-over-six sashes in
# regular bays, stone string course and cornice under a brick parapet, hipped slate roofs. The long north
# front has a taller three-storey five-bay centre block standing forward, with a columned stone porch
# carrying a balcony, a pyramid roof and a white clock cupola with an open lantern and green copper dome;
# secondary stone doorcases in the wings and on the west end (towards Canterbury Street).
# Built on the mapped OpenStreetMap footprint "Charing House Care Home" (data/tiles/t_1_1.json): ground
# 75.9 m, walls 7.7 m, roof 11.4 m above ground. Layout follows the game's box builder
# (scripts/lm_gillingham.gd _municipal); look from the owner's Gemini render
# (docs/gemini/landmarks/gillingham_municipal.png).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_gillingham_municipal.py
# (log: tools/blender/gillingham_municipal.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
# Everything is built in a local frame squared to the building (lx east along the long front, ly north),
# then turned by ANG about the origin into the game's orientation.
import bpy, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, prism, hip_roof, finish, reset

LOG = os.path.join(kit.HERE, "gillingham_municipal.log")
EXTRA = os.environ.get("GM_EXTRA", "")

OX, OZ, Y0 = 1587.99, 1609.88, 75.6     # kit centre of the old builder; mapped ground 75.9 less 0.3
# mapped footprint (game x, z), first point (1555.6, 1590.4)
FOOT = [(1555.6, 1590.4), (1583.4, 1592.4), (1583.4, 1591.5), (1595.0, 1592.3), (1594.9, 1592.9),
        (1622.9, 1594.9), (1620.5, 1627.8), (1611.8, 1627.2), (1611.9, 1626.5), (1592.6, 1625.1),
        (1592.4, 1628.3), (1580.9, 1627.4), (1581.1, 1624.3), (1561.5, 1622.9), (1561.5, 1623.3),
        (1553.3, 1622.7)]
# the game's kit axes (u runs south, v west): local east = -v, local north = -u
AXg = Vector((-0.0728, 0.9973)).normalized()
Eg = Vector((AXg.y, -AXg.x))          # game (x, z) of local +x  (= -AY)
Ng = -AXg                             # game (x, z) of local +y
ANG = math.atan2(-Eg.y, Eg.x)         # Blender turn of the local frame

BRICK, STONE, SLATE, LEAD = "ch_brick_old", "ch_ashlar_lt", "ch_slate", "#5d6065"
GLASS, FRAME, DOOR, DARK = "glass", "#eeeeea", "#3b2a22", "#2a2826"
PAINT, COPPER = "#e9e7df", "#6fa08f"

PL = 1.1          # plinth top
SC = 4.35         # string course
CORN = 7.8        # eaves cornice (wings)
PAR = 8.9         # wing parapet top (mapped walls 7.7 m above 75.9 = 8.0 here; parapet above)
COP = 9.02
RTOP = 11.7       # mapped roof 11.4 m above ground
CCORN = 10.9      # centre block cornice
CPAR = 12.0
CCOP = 12.12
CRISE = 3.0


def LOC(p):
    d = Vector((p[0] - OX, p[1] - OZ))
    return Vector((d.dot(Eg), d.dot(Ng)))


def ccw(r):
    area = sum(r[i].x * r[(i + 1) % len(r)].y - r[(i + 1) % len(r)].x * r[i].y for i in range(len(r)))
    return r if area > 0 else list(reversed(r))


def offset(r, d):
    n = len(r)
    out = []
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        n1 = Vector(((b - a).y, -(b - a).x)).normalized()
        n2 = Vector(((c - b).y, -(c - b).x)).normalized()
        bis = (n1 + n2).normalized()
        out.append(b + bis * (d / max(0.35, bis.dot(n1))))
    return out


def frustum(key, r0, z0, r1, z1, top=True):
    n = len(r0)
    v = [(p.x, p.y, z0) for p in r0] + [(p.x, p.y, z1) for p in r1]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    if top:
        f.append(tuple(range(n, 2 * n)))
    return poly(key, v, f)


def rect(x0, y0, x1, y1):
    return [Vector((x0, y0)), Vector((x1, y0)), Vector((x1, y1)), Vector((x0, y1))]


def P(r):
    return [tuple(p) for p in r]


class Edge:
    def __init__(self, a, b):
        self.a, self.b = a, b
        self.len = (b - a).length
        self.d = (b - a).normalized()
        self.n = Vector((self.d.y, -self.d.x))
        self.rot = math.atan2(self.d.y, self.d.x)

    def p(self, t, off):
        return self.a + self.d * t + self.n * off

    def box(self, key, t, off, z0, sx, sy, sz):
        c = self.p(t, off)
        return box(key, c.x, c.y, z0, sx, sy, sz, self.rot)

    def quad(self, key, t, off, z0, w, h):
        p0, p1 = self.p(t - w / 2, off), self.p(t + w / 2, off)
        return poly(key, [(p0.x, p0.y, z0), (p1.x, p1.y, z0), (p1.x, p1.y, z0 + h), (p0.x, p0.y, z0 + h)], [(0, 1, 2, 3)])

    def fan(self, key, t, off, zc, r, segs=12):
        c = self.p(t, off)
        v = [(c.x, c.y, zc)]
        for i in range(segs):
            a = 2 * math.pi * i / segs
            q = c + self.d * (math.cos(a) * r)
            v.append((q.x, q.y, zc + math.sin(a) * r))
        return poly(key, v, [(0, 1 + i, 1 + (i + 1) % segs) for i in range(segs)])


def sash(e, t, z0, w, h, sill=True, o=0.0):
    """Six-over-six white sash just proud of the wall, stone sill."""
    e.quad(FRAME, t, 0.02 + o, z0 - 0.07, w + 0.14, h + 0.14)
    e.quad(GLASS, t, 0.035 + o, z0, w, h)
    e.quad(FRAME, t, 0.045 + o, z0 + h * 0.5 - 0.035, w, 0.07)
    for k in (1, 2):
        e.quad(FRAME, t - w / 2 + w * k / 3, 0.045 + o, z0, 0.04, h)
    for k in (0.25, 0.75):
        e.quad(FRAME, t, 0.045 + o, z0 + h * k - 0.02, w, 0.04)
    if sill:
        e.box(STONE, t, 0.09 + o, z0 - 0.17, w + 0.3, 0.2, 0.12)


def doorcase(e, t, w=1.5, h=2.6, balcony=False):
    """Stone doorcase with a hood (and a small iron balcony over it), steps."""
    e.box(STONE, t, 0.1, 0.3, w + 0.9, 0.22, h + 1.2)
    e.quad(DOOR, t, 0.215, 0.5, w, h)
    e.quad(GLASS, t, 0.215, 0.6 + h, w, 0.55)
    e.quad(FRAME, t, 0.22, 0.6 + h + 0.25, w, 0.05)
    e.box(STONE, t, 0.3, h + 1.5, w + 1.5, 0.6, 0.25)
    e.box(STONE, t, 0.55, -0.4, w + 1.6, 1.0, 0.9)
    if balcony:
        e.box(STONE, t, 0.55, h + 1.75, w + 1.6, 1.1, 0.12)
        rail(e, t, 1.05, h + 1.87, w + 1.5, 0.95)


def rail(e, t, off, z0, w, depth):
    """Low iron railing: front rail, two returns, bars."""
    hh = 0.9
    e.box(DARK, t, off, z0 + hh - 0.05, w, 0.06, 0.05)
    n = max(3, int(w / 0.3))
    for i in range(n + 1):
        e.box(DARK, t - w / 2 + w * i / n, off, z0, 0.035, 0.035, hh - 0.05)
    for s in (-1, 1):
        e.box(DARK, t + s * w / 2, off - depth / 2, z0 + hh - 0.05, 0.05, depth, 0.05)
        e.box(DARK, t + s * w / 2, off - depth / 2, z0, 0.035, 0.035, hh - 0.05)


def pipe(e, t, top):
    e.box(DARK, t, 0.08, 0.0, 0.12, 0.12, top)
    e.box(DARK, t, 0.1, top - 0.35, 0.28, 0.2, 0.3)


def bays(L, step):
    k = max(1, int((L - 0.6) / step) + 1)
    k = min(k, max(1, int(L / step)))
    m = (L - (k - 1) * step) / 2
    return [m + step * i for i in range(k)]


def build():
    ring = ccw([LOC(p) for p in FOOT])
    n = len(ring)
    edges = [Edge(ring[i], ring[(i + 1) % n]) for i in range(n)]
    xs = [p.x for p in ring]
    ys = [p.y for p in ring]
    lines = ["local footprint: " + " ".join("(%.2f,%.2f)" % (p.x, p.y) for p in ring)]
    lines.append("ANG %.3f deg" % math.degrees(ANG))

    # --- main body: brick walls up to the parapet, stone plinth, string course, cornice, coping
    prism(BRICK, P(ring), -0.6, PAR)
    prism(STONE, P(offset(ring, 0.1)), -0.6, PL)
    prism(STONE, P(offset(ring, 0.05)), PL, PL + 0.15)
    prism(STONE, P(offset(ring, 0.06)), SC, SC + 0.22)
    prism(STONE, P(offset(ring, 0.14)), CORN, CORN + 0.18)
    prism(STONE, P(offset(ring, 0.28)), CORN + 0.18, CORN + 0.4)
    prism(STONE, P(offset(ring, 0.08)), PAR, COP)
    prism(LEAD, P(offset(ring, -0.4)), COP, COP + 0.03)

    # centre front edge (north projection) and the tall centre block behind it
    front = next(e for e in edges if e.n.y > 0.9 and e.p(e.len / 2, 0).y > 17.7)
    cx0, cx1 = min(front.a.x, front.b.x), max(front.a.x, front.b.x)
    yN0 = min(p.y for p in ring if p.y > 0)
    cy0 = yN0 - 0.5 - 2 * (RTOP - COP) / math.tan(math.radians(31))   # flush with the court eaves
    tb = ccw([front.a, front.b, Vector((front.b.x, cy0)), Vector((front.a.x, cy0))])
    prism(BRICK, P(tb), 6.0, CPAR)
    prism(STONE, P(offset(tb, 0.14)), CCORN, CCORN + 0.18)
    prism(STONE, P(offset(tb, 0.28)), CCORN + 0.18, CCORN + 0.42)
    prism(STONE, P(offset(tb, 0.08)), CPAR, CCOP)
    # stone quoin strips up the two front corners of the centre block
    for p in (front.a, front.b):
        sgn = 1 if p.x > (cx0 + cx1) / 2 else -1
        box(STONE, p.x - sgn * 0.3, p.y - 0.3 + 0.04, PL, 0.68, 0.68, CCORN - PL)

    # --- roofs: one deep hipped slate roof over the wings with a lead flat, the centre block's own hip
    xa, xb = min(xs), max(xs)
    yS = -14.9
    yN = min(p.y for p in ring if p.y > 0)
    base = rect(xa + 0.5, yS + 0.5, xb - 0.5, yN - 0.5)
    run = (RTOP - COP) / math.tan(math.radians(31))
    topr = offset(base, -run)
    court = offset(base, -2 * run)
    # four double-pitched ranges round an inner court (lead flat at the bottom)
    frustum(SLATE, base, COP, topr, RTOP, top=False)
    frustum(SLATE, topr, RTOP, court, COP + 0.05, top=False)
    # the south centre projection: its own low hip running back into the main roof
    sp = next(e for e in edges if e.n.y < -0.9 and e.p(e.len / 2, 0).y < -17.5)
    hip_roof(SLATE, min(sp.a.x, sp.b.x), max(sp.a.x, sp.b.x), sp.a.y, yS + 2.4, COP, 1.5, over=-0.3)
    hip_roof(SLATE, cx0, cx1, cy0, front.p(front.len / 2, 0).y, CCOP, CRISE, over=-0.25)
    lines.append("wing roof top %.2f, centre ridge %.2f" % (RTOP, CCOP + CRISE + 0.25 * CRISE / 4.5))

    # small roof vents on the wing slopes (as in the render)
    for vx in (-24.0, -14.0, 14.0, 24.0):
        box(LEAD, vx, yN - 2.3, 9.9, 0.7, 0.5, 0.45)

    # --- facades
    G1, GH = 1.6, 2.3       # ground floor sashes
    F1, FH = 5.0, 2.3       # first floor
    S1, SH = 9.25, 1.35     # centre block second floor
    for e in edges:
        if e.len < 1.5:
            continue
        mid = e.p(e.len / 2, 0)
        if e is front:
            ts = [e.len / 2 + (i - 2) * 2.25 for i in range(5)]
            for i, t in enumerate(ts):
                if i != 2:
                    sash(e, t, G1, 1.1, GH)
                    sash(e, t, F1, 1.1, FH)
                sash(e, t, S1, 1.1, SH)
            porch(e, ts[2])
            for t in (0.25, e.len - 0.25):
                pipe(e, t, CCORN - 0.05)
            continue
        if e.n.y > 0.9:                                   # north wings
            ts = bays(e.len, 3.4)
            ends = sorted(ts, key=lambda t: -abs(e.p(t, 0).x))
            dr = ends[1]
            for t in ts:
                if t == dr:
                    doorcase(e, t)
                else:
                    sash(e, t, G1, 1.2, GH)
                sash(e, t, F1, 1.2, FH + (0.25 if t == dr else 0.0))
            for i in (1, 4, 6):
                if i < len(ts):
                    pipe(e, (ts[i] + ts[i - 1]) / 2, CORN - 0.05)
        elif e.n.y < -0.9:                                # south (back) front
            ts = bays(e.len, 3.4) if e.len > 4.0 else [e.len / 2]
            for t in ts:
                sash(e, t, G1, 1.2, GH, sill=e.len > 6)
                sash(e, t, F1, 1.2, FH, sill=e.len > 6)
        elif abs(e.n.x) > 0.9 and e.len > 20:             # east and west ends
            ts = bays(e.len, 3.4)
            mt = min(ts, key=lambda t: abs(t - e.len / 2))
            west = e.n.x < 0
            for t in ts:
                if t == mt and west:
                    doorcase(e, t, balcony=True)
                    sash(e, t, F1, 1.2, FH + 0.25)
                    continue
                sash(e, t, G1, 1.2, GH)
                sash(e, t, F1, 1.2, FH)
            for t in (0.3, e.len - 0.3):
                pipe(e, t, CORN - 0.05)

    # --- the clock cupola on the centre block roof
    ccx = (cx0 + cx1) / 2
    ccy = (cy0 + front.p(front.len / 2, 0).y) / 2
    cupola(Vector((ccx, ccy)))
    return lines


def porch(e, t):
    """Columned stone porch with a balcony on it, steps, door; tall window over it."""
    w = 1.6
    e.box(STONE, t, 0.1, 0.3, 3.0, 0.22, 4.0)
    e.quad(DOOR, t, 0.215, 0.6, w, 2.75)
    e.quad(GLASS, t, 0.215, 3.45, w, 0.6)
    e.quad(FRAME, t, 0.22, 3.72, w, 0.05)
    for s in (-1, 1):
        for dt in (0.8, 1.5):
            p = e.p(t + s * dt, 1.45)
            cyl(STONE, p.x, p.y, 0.6, 0.25, 0.27, 8)
            cyl(STONE, p.x, p.y, 0.85, 3.2, 0.2, 10, 0.18)
            box(STONE, p.x, p.y, 4.05, 0.5, 0.5, 0.2, e.rot)
        e.box(STONE, t + s * 1.15, 0.27, 0.6, 0.5, 0.15, 3.65)     # pilaster responds
    e.box(STONE, t, 0.85, 4.25, 4.0, 1.75, 0.45)                  # entablature
    e.box(STONE, t, 0.9, 4.7, 4.3, 1.85, 0.12)
    rail(e, t, 1.72, 4.82, 4.1, 1.7)
    e.box(STONE, t, 1.1, -0.4, 4.6, 2.2, 1.0)                     # platform and steps
    e.box(STONE, t, 2.55, -0.4, 4.0, 0.7, 0.65)
    e.box(STONE, t, 3.05, -0.4, 3.6, 0.5, 0.35)
    # balcony window with stone surround
    e.box(STONE, t, 0.06, F1_ - 0.25, 1.9, 0.12, 2.95)
    sash(e, t, F1_ - 0.1, 1.2, 2.6, sill=False, o=0.11)   # in front of the surround's face (0.12)
    e.box(STONE, t, 0.2, F1_ + 2.7, 2.2, 0.35, 0.2)


F1_ = 4.95


def cupola(c):
    S = 1.3
    z0, z1 = 13.9, 16.8
    sq = ccw(rect(c.x - S, c.y - S, c.x + S, c.y + S))
    prism(PAINT, P(sq), z0, z1)
    prism(PAINT, P(offset(sq, 0.15)), z1, z1 + 0.25)
    prism(PAINT, P(offset(sq, 0.06)), z0, z0 + 0.3)
    for i in range(4):
        e = Edge(sq[i], sq[(i + 1) % 4])
        e.fan(DARK, S, 0.01, 15.55, 0.85, 16)
        e.fan("#f4f2ea", S, 0.03, 15.55, 0.72, 16)
        e.box(DARK, S, 0.05, 15.5, 0.06, 0.03, 0.55)
        e.box(DARK, S + 0.2, 0.05, 15.52, 0.42, 0.03, 0.06)
    # open octagonal lantern: dark core, eight columns, entablature, copper dome, finial
    z = z1 + 0.25
    cyl(DARK, c.x, c.y, z, 1.6, 0.75, 8)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        q = c + Vector((math.cos(a), math.sin(a))) * 1.0
        cyl(PAINT, q.x, q.y, z, 1.6, 0.1, 6)
    cyl(PAINT, c.x, c.y, z + 1.6, 0.25, 1.2, 8)
    zz = z + 1.85
    for h, r0, r1 in ((0.45, 1.15, 1.0), (0.45, 1.0, 0.7), (0.4, 0.7, 0.3), (0.2, 0.3, 0.12)):
        cyl(COPPER, c.x, c.y, zz, h, r0, 12, r1)
        zz += h
    cyl(COPPER, c.x, c.y, zz, 0.25, 0.16, 8)
    cyl(DARK, c.x, c.y, zz + 0.25, 0.9, 0.04, 6)
    return zz + 1.15


def turn_all():
    m = Matrix.Rotation(ANG, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(m)
            ob.data.update()


if __name__ == "__main__":
    out = []
    try:
        reset()
        kit.mat(GLASS, "#1e2a33")
        kit.mat(STONE, "#e2d9c4")
        lines = build()
        turn_all()
        out += lines
        out.append(finish("gillingham_municipal", cam=(-0.55, 1.2, 0.5), lens=45, zoom=1.0))
        if EXTRA:
            sc = bpy.context.scene
            co = sc.camera
            ob = bpy.data.objects["gillingham_municipal"]
            bb = [ob.matrix_world @ Vector(cc) for cc in ob.bound_box]
            mid = sum(bb, Vector((0, 0, 0))) / 8
            size = max((a - b).length for a in bb for b in bb)
            for nm, d, k, tgt in (("back", (0.6, -1.0, 0.5), 1.25, None), ("front", (0.1, 1.0, 0.18), 0.75, None),
                                  ("west", (-1.0, 0.3, 0.3), 1.2, None), ("cupola", (0.3, 1.0, 0.35), 0.28, (0, 13.0, 15.0))):
                c0 = mid if tgt is None else Vector(tgt)
                if tgt is not None:
                    c0 = Matrix.Rotation(ANG, 4, "Z") @ c0
                dv = Vector(d).normalized()
                co.location = c0 + dv * size * k
                co.rotation_euler = (c0 - co.location).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(EXTRA, "gm_%s.png" % nm)
                bpy.ops.render.render(write_still=True)
    except Exception:
        out.append("FAILED\n%s" % traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
