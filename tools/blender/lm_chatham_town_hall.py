# Former Chatham Town Hall (1900), now the Brook Theatre, The Brook, Chatham: Bath-stone Baroque civic
# building of three storeys on a rusticated ground storey, giant engaged columns on the two street fronts,
# arched first-floor windows, balustraded parapet with pedimented centrepieces and corner turrets, slate
# mansard roof with a small copper cupola, and the tall square clock tower at the north end of The Brook
# front with clock faces, an open columned lantern and a green copper dome.
# The owner's Gemini render shows red brick infill; the real building is stone all over, so stone is used.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_chatham_town_hall.py
#      (log: tools/blender/chatham_town_hall.log)
# Coordinates: Blender x = game x - OX, Blender y = -(game z - OZ), z = height above Y0 (4.9 m).
import bpy, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "chatham_town_hall.log")
EXTRA = os.environ.get("CTH_EXTRA", "")

OX, OZ, Y0 = -287.2, 535.4, 4.9
# mapped footprint (OSM, game metres), first point (-281.7, 513.1)
FOOT = [(-281.7, 513.1), (-289.8, 517.9), (-303.5, 535.7), (-303.8, 539.4), (-292.8, 557.5), (-264.9, 540.9)]
# the game's kit axes for this building (scripts/lm_chatham.gd _town_hall)
AX = Vector((-0.517, -0.856)).normalized()
AY = Vector((-AX.y, AX.x))

STONE, DRESS, BASE = "ch_ashlar", "ch_ashlar_lt", "ch_ashlar_base"
SLATE, GLASS, FRAME, JOINT = "ch_slate", "glass", "#e6e0cf", "#7a7364"
COPPER, DOOR, DARK = "#6fa08f", "#5a1e22", "#2a2826"
H = 11.8            # top of the main cornice above Y0 (mapped wall height 11.5 m above 5.2 m ground)
PAR = 12.95         # top of the parapet / balustrade


def L(p):
    return Vector((p[0] - OX, -(p[1] - OZ)))


def UV(u, v):
    """Blender plan point of the game kit's (u, v)."""
    g = AX * u + AY * v
    return Vector((g.x, -g.y))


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


def solid(key, verts, faces):
    """Convex solid: faces turned to point away from the centroid."""
    vs = [Vector(v) for v in verts]
    c = sum(vs, Vector((0, 0, 0))) / len(vs)
    ff = []
    for f in faces:
        p = [vs[i] for i in f]
        nrm = (p[1] - p[0]).cross(p[2] - p[0])
        fc = sum(p, Vector((0, 0, 0))) / len(p)
        ff.append(tuple(f) if nrm.dot(fc - c) >= 0 else tuple(reversed(f)))
    return poly(key, [tuple(v) for v in vs], ff)


def frustum(key, r0, z0, r1, z1, top=True):
    n = len(r0)
    v = [(p.x, p.y, z0) for p in r0] + [(p.x, p.y, z1) for p in r1]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    if top:
        f.append(tuple(range(n, 2 * n)))
    return poly(key, v, f)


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

    def fan(self, key, t, off, zc, r, segs=8, full=False):
        c = self.p(t, off)
        span = 2 * math.pi if full else math.pi
        v = [(c.x, c.y, zc)]
        for i in range(segs + 1):
            a = span * i / segs
            q = c + self.d * (math.cos(a) * r)
            v.append((q.x, q.y, zc + math.sin(a) * r))
        return poly(key, v, [(0, i, i + 1) for i in range(1, segs + 1)])

    def ring(self, key, t, off, zc, r0, r1, segs=8):
        """Front face of a semicircular stone arch band."""
        c = self.p(t, off)
        v = []
        for i in range(segs + 1):
            a = math.pi * i / segs
            for r in (r0, r1):
                q = c + self.d * (math.cos(a) * r)
                v.append((q.x, q.y, zc + math.sin(a) * r))
        return poly(key, v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(segs)])

    def gable(self, key, t, w, z0, rise, off0, off1):
        p0, p1, pm = self.p(t - w / 2, off0), self.p(t + w / 2, off0), self.p(t, off0)
        q0, q1, qm = self.p(t - w / 2, off1), self.p(t + w / 2, off1), self.p(t, off1)
        v = [(p0.x, p0.y, z0), (p1.x, p1.y, z0), (pm.x, pm.y, z0 + rise),
             (q0.x, q0.y, z0), (q1.x, q1.y, z0), (qm.x, qm.y, z0 + rise)]
        return solid(key, v, [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])


def rect_window(e, t, z0, w, h, sill=True, head=True, frame=True, o=0.0):
    if frame:
        e.quad(FRAME, t, 0.02 + o, z0 - 0.06, w + 0.12, h + 0.12)
    e.quad(GLASS, t, 0.035 + o, z0, w, h)
    e.quad(FRAME, t, 0.045 + o, z0 + h * 0.62, w, 0.06)
    if sill:
        e.box(DRESS, t, 0.1 + o, z0 - 0.2, w + 0.35, 0.2, 0.14)
    if head:
        e.box(DRESS, t, 0.08 + o, z0 + h + 0.06, w + 0.4, 0.16, 0.22)


def arch_window(e, t, z0, w, h, band=True):
    r = w / 2
    e.quad(FRAME, t, 0.02, z0 - 0.06, w + 0.12, h + 0.06)
    e.fan(FRAME, t, 0.02, z0 + h, r + 0.06, 6)
    e.quad(GLASS, t, 0.035, z0, w, h)
    e.fan(GLASS, t, 0.035, z0 + h, r, 6)
    e.quad(FRAME, t, 0.045, z0 + h - 0.03, w, 0.06)
    e.box(DRESS, t, 0.1, z0 - 0.2, w + 0.4, 0.22, 0.14)
    if band:
        e.ring(DRESS, t, 0.06, z0 + h, r + 0.08, r + 0.32, 6)
        e.box(DRESS, t, 0.1, z0 + h + r + 0.05, 0.3, 0.14, 0.42)   # keystone


def door(e, t, w, h, steps=True):
    r = w / 2
    e.box(DRESS, t, 0.12, 0.3, w + 0.9, 0.24, h + r + 0.35)           # stone surround
    e.quad(DOOR, t, 0.25, 0.3, w, h)
    e.fan(DOOR, t, 0.25, 0.3 + h, r, 8)
    e.fan(GLASS, t, 0.26, 0.3 + h, r * 0.8, 6)
    e.ring(DRESS, t, 0.26, 0.3 + h, r + 0.05, r + 0.3, 8)
    if steps:
        e.box(DRESS, t, 0.6, 0.0, w + 1.6, 1.2, 0.3)
        e.box(DRESS, t, 0.35, 0.3, w + 1.2, 0.5, 0.15)


def balustrade(e, t0, t1, piers):
    L_ = t1 - t0
    tm = (t0 + t1) / 2
    e.box(DRESS, tm, -0.05, H + 0.1, L_, 0.42, 0.22)
    e.box(DRESS, tm, -0.05, PAR - 0.2, L_ + 0.1, 0.46, 0.2)
    k = int(L_ / 0.5)
    for i in range(k):
        t = t0 + (i + 0.5) * L_ / k
        if min(abs(t - p) for p in piers) < 0.45:
            continue
        e.box(DRESS, t, -0.05, H + 0.32, 0.16, 0.16, PAR - 0.2 - H - 0.32)
    for p in piers:
        if t0 - 0.1 <= p <= t1 + 0.1:
            e.box(DRESS, p, -0.05, H + 0.1, 0.55, 0.55, PAR - H + 0.05)
            e.box(DRESS, p, -0.05, PAR + 0.15, 0.25, 0.25, 0.5)      # urn
            e.box(DRESS, p, -0.05, PAR + 0.65, 0.4, 0.4, 0.15)


def parapet(e, t0, t1):
    e.box(STONE, (t0 + t1) / 2, -0.15, H, t1 - t0, 0.3, PAR - H)
    e.box(DRESS, (t0 + t1) / 2, -0.15, PAR - 0.15, t1 - t0 + 0.1, 0.42, 0.15)


def inside(p, r):
    n = len(r)
    for i in range(n):
        a, b = r[i], r[(i + 1) % n]
        if (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) < 0:
            return False
    return True


def tower(tc, body):
    T = 6.4
    S = 3.2
    TOP = 24.0
    sq = ccw([tc + UV(-S, -S), tc + UV(S, -S), tc + UV(S, S), tc + UV(-S, S)])
    prism(STONE, [tuple(p) for p in sq], 0.0, TOP)
    prism(BASE, [tuple(p) for p in offset(sq, 0.15)], 0.0, 4.2)
    for z in (1.4, 2.8):
        prism(JOINT, [tuple(p) for p in offset(sq, 0.155)], z, z + 0.06)
    for z, h, o in ((4.2, 0.4, 0.3), (H - 0.9, 0.9, 0.2), (H, 0.35, 0.45), (17.2, 0.5, 0.35), (23.3, 0.7, 0.45)):
        prism(DRESS, [tuple(p) for p in offset(sq, o)], z, z + h)
    # corner quoins: a strip of paler stone up each corner
    for p in sq:
        out = (p - tc).normalized()
        q = p + out * 0.05
        box(DRESS, q.x, q.y, 4.6, 0.75, 0.75, 17.2 - 4.6 - 0.05, math.atan2(UV(1, 0).y, UV(1, 0).x))
        q = p + out * 0.05
        box(DRESS, q.x, q.y, 17.7, 0.75, 0.75, 23.3 - 17.7, math.atan2(UV(1, 0).y, UV(1, 0).x))
    faces = [Edge(sq[i], sq[(i + 1) % 4]) for i in range(4)]
    for e in faces:
        m = T / 2
        # tall belfry/stair window, small window over it, clock face with pediment above
        arch_window(e, m, 12.6, 1.3, 3.2)
        if not inside(e.p(m, 0.6), body):
            rect_window(e, m, 8.6, 1.0, 1.4)
            if e.n.dot(UV(0, -1)) > 0.95:
                door(e, m, 2.0, 3.0)                                   # main entrance in the tower base
            else:
                rect_window(e, m, 1.0, 1.2, 2.1, o=0.16)
            arch_window(e, m, 5.0, 1.3, 1.9)
        e.fan("#3a3632", m, 0.06, 20.3, 1.6, 16, full=True)
        e.fan("#f1ead2", m, 0.1, 20.3, 1.35, 16, full=True)
        e.box(DARK, m, 0.13, 20.3, 0.1, 0.03, 1.0)                      # minute hand
        e.box(DARK, m + 0.3, 0.13, 20.25, 0.65, 0.03, 0.1)             # hour hand
        e.box(DRESS, m, 0.1, 18.2, 3.6, 0.2, 0.25)                      # clock sill
        e.gable(DRESS, m, 3.8, 22.2, 0.9, -0.05, 0.25)
        e.box(DRESS, m, 0.1, 22.0, 3.9, 0.3, 0.22)
    # lantern platform, corner piers with urns
    prism(STONE, [tuple(p) for p in offset(sq, -0.3)], TOP, TOP + 0.8)
    for p in sq:
        inw = (tc - p).normalized()
        q = p + inw * 0.6
        box(DRESS, q.x, q.y, TOP + 0.8, 0.8, 0.8, 1.2, math.atan2(UV(1, 0).y, UV(1, 0).x))
        cyl(DRESS, q.x, q.y, TOP + 2.0, 0.7, 0.32, 8, 0.12)
    # low balustrade round the platform
    for e in faces:
        e.box(DRESS, T / 2, -0.35, TOP + 0.8, T - 1.4, 0.25, 0.12)
        e.box(DRESS, T / 2, -0.35, TOP + 1.6, T - 1.4, 0.3, 0.12)
        for i in range(5):
            e.box(DRESS, 1.4 + i * 0.9, -0.35, TOP + 0.92, 0.14, 0.14, 0.68)
    # octagonal open lantern: dark core, eight columns, entablature, copper dome and finial
    z = TOP + 0.8
    cyl(DARK, tc.x, tc.y, z, 4.0, 1.75, 8)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        q = tc + Vector((math.cos(a), math.sin(a))) * 2.15
        cyl(DRESS, q.x, q.y, z, 4.0, 0.24, 6, 0.2)
    cyl(DRESS, tc.x, tc.y, z + 4.0, 0.5, 2.7, 8)
    cyl(DRESS, tc.x, tc.y, z + 4.5, 0.5, 2.3, 8, 2.15)
    zz = z + 5.0
    for h, r0, r1 in ((0.7, 2.15, 2.0), (0.8, 2.0, 1.6), (0.7, 1.6, 1.0), (0.5, 1.0, 0.25)):
        cyl(COPPER, tc.x, tc.y, zz, h, r0, 12, r1)
        zz += h
    cyl(COPPER, tc.x, tc.y, zz, 0.5, 0.25, 8)
    cyl(DARK, tc.x, tc.y, zz + 0.5, 1.4, 0.06, 6)
    cyl(DARK, tc.x, tc.y, zz + 1.2, 0.25, 0.22, 8)
    return sq, faces, zz + 1.9


def turret(c):
    cyl(DRESS, c.x, c.y, H, 2.2, 0.85, 8, 0.75)
    cyl(DRESS, c.x, c.y, H + 2.2, 0.3, 1.0, 8)
    cyl(STONE, c.x, c.y, H + 2.5, 0.9, 0.85, 8, 0.12)
    cyl(DRESS, c.x, c.y, H + 3.4, 0.4, 0.14, 6, 0.04)


def build():
    r = ccw([L(p) for p in FOOT])
    n = len(r)
    # body, rusticated ground storey with channelled joints, bands, entablature and cornice
    prism(STONE, [tuple(p) for p in r], -0.2, H)
    prism(BASE, [tuple(p) for p in offset(r, 0.12)], -0.2, 4.2)
    for z in (1.4, 2.8):
        prism(JOINT, [tuple(p) for p in offset(r, 0.125)], z, z + 0.06)
    prism(DRESS, [tuple(p) for p in offset(r, 0.25)], 4.2, 4.6)
    prism(DRESS, [tuple(p) for p in offset(r, 0.1)], 7.9, 8.15)
    prism(DRESS, [tuple(p) for p in offset(r, 0.12)], H - 1.1, H - 0.3)
    prism(DRESS, [tuple(p) for p in offset(r, 0.5)], H - 0.3, H)
    # slate mansard over the whole block with a flat lead top
    inner = offset(r, -0.6)
    frustum(SLATE, inner, H, offset(r, -4.6), H + 4.4)
    # edges, named by the street they face
    edges = [Edge(r[i], r[(i + 1) % n]) for i in range(n)]
    tc = UV(1.8, -13.3)
    brook = whiff = None
    for e in edges:
        if e.len > 18 and e.n.dot(UV(0, -1)) > 0.95:
            brook = e
        elif e.len > 28 and e.n.dot(UV(-1, 0)) > 0.95:
            whiff = e
    # tower (its south-west face lines up with The Brook front)
    sq, tfaces, ttop = tower(tc, r)
    # The Brook front: tower at the north end, five bays, pedimented centre, corner entrance
    tw = (tc - brook.a).dot(brook.d) + 3.25           # end of the tower along the front
    bays = [tw + 1.25 + 2.75 * i for i in range(5)]
    for e, bts, ped, doors in ((brook, bays, bays[2], [bays[4]]),
                               (whiff, [1.65 + 3.25 * i for i in range(10)], 1.65 + 3.25 * 4.5, [1.65 + 3.25 * 4, 1.65 + 3.25 * 5])):
        cols = [bts[0] - (bts[1] - bts[0]) / 2] + [(bts[i] + bts[i + 1]) / 2 for i in range(len(bts) - 1)] + [bts[-1] + (bts[1] - bts[0]) / 2]
        for t in bts:
            if t in doors:
                door(e, t, 1.7, 2.6)
            else:
                rect_window(e, t, 1.0, 1.25, 2.1, sill=True, head=False, o=0.13)
                e.box(DRESS, t, 0.28, 3.25, 0.4, 0.2, 0.7)          # keystone over the ground window
            arch_window(e, t, 5.0, 1.35, 1.9)
            rect_window(e, t, 8.65, 1.15, 1.55)
        for c in cols:
            if c < 0.3 or c > e.len - 0.3:
                continue
            p = e.p(c, 0.2)
            box(DRESS, p.x, p.y, 4.6, 0.9, 0.9, 0.35, e.rot)        # base
            cyl(DRESS, p.x, p.y, 4.95, 5.35, 0.32, 8, 0.28)          # engaged column shaft
            box(DRESS, p.x, p.y, 10.3, 0.85, 0.85, 0.4, e.rot)       # capital
        # pedimented centrepiece: attic with a round window and a triangular pediment
        e.box(STONE, ped, 0.15, H, 6.4, 0.6, 1.8)
        e.box(DRESS, ped, 0.25, H + 1.8, 6.9, 0.8, 0.25)
        e.gable(DRESS, ped, 7.0, H + 2.05, 1.7, -0.15, 0.6)
        e.fan(DRESS, ped, 0.47, H + 0.95, 0.65, 10, full=True)
        e.fan(GLASS, ped, 0.5, H + 0.95, 0.45, 10, full=True)
        e.box(DRESS, ped, 0.65, H + 3.75, 0.5, 0.5, 0.6)              # finial figure on the apex
        start = tw if e is brook else 0.0
        piers = [start + 0.3] + [c for c in cols if start + 0.5 < c < e.len - 0.5] + [e.len - 0.3]
        lo, hi = ped - 3.2, ped + 3.2
        balustrade(e, start, lo, [p for p in piers if p < lo] + [lo])
        balustrade(e, hi, e.len, [hi] + [p for p in piers if p > hi])
    # the other faces: same storeys, plainer
    for e in edges:
        if e is brook or e is whiff:
            continue
        t0 = 0.0
        t1 = e.len
        if e.len < 6.0:
            # short splayed corner beside the tower: one window column
            if (e.p(e.len / 2, 0) - tc).length > 5.0:
                rect_window(e, e.len / 2, 1.0, 1.1, 2.0, o=0.13)
                arch_window(e, e.len / 2, 5.0, 1.2, 1.9)
                rect_window(e, e.len / 2, 8.65, 1.0, 1.5)
            parapet(e, t0, t1)
            continue
        k = max(1, int(e.len / 3.4))
        for i in range(k):
            t = t0 + (i + 0.5) * e.len / k
            if (e.p(t, 0) - tc).length < 4.6:
                continue
            rect_window(e, t, 1.0, 1.2, 2.0, sill=False, head=False, o=0.13)
            if e.len > 15 and e.n.dot(UV(1, -1).normalized()) > 0.7:
                arch_window(e, t, 5.0, 1.3, 1.9)               # the splayed front to The Brook
            else:
                rect_window(e, t, 5.0, 1.25, 2.3)
            rect_window(e, t, 8.65, 1.1, 1.5, sill=False, head=False)
        parapet(e, t0, t1)
    # corner turrets on the two street corners
    for c in (brook.b, whiff.b):
        cen = sum(r, Vector((0, 0))) / n
        turret(c + (cen - c).normalized() * 0.9)
    # roof: cupola on the ridge, chimney stacks
    cen = sum(offset(r, -4.6), Vector((0, 0))) / n
    zr = H + 4.4
    cyl(DRESS, cen.x, cen.y, zr, 0.5, 1.5, 8)
    cyl(DARK, cen.x, cen.y, zr + 0.5, 1.5, 1.05, 8)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        q = cen + Vector((math.cos(a), math.sin(a))) * 1.15
        cyl(DRESS, q.x, q.y, zr + 0.5, 1.5, 0.13, 4)
    cyl(DRESS, cen.x, cen.y, zr + 2.0, 0.3, 1.45, 8)
    cyl(COPPER, cen.x, cen.y, zr + 2.3, 0.8, 1.3, 10, 0.8)
    cyl(COPPER, cen.x, cen.y, zr + 3.1, 0.5, 0.8, 10, 0.15)
    cyl(DARK, cen.x, cen.y, zr + 3.6, 0.9, 0.05, 6)
    for (u, v) in ((-12.0, 13.5), (12.0, 12.5), (-13.5, -2.0), (9.0, -2.0)):
        p = UV(u, v)
        box(STONE, p.x, p.y, H + 1.0, 1.6, 0.9, 5.3, math.atan2(UV(1, 0).y, UV(1, 0).x))
        box(DRESS, p.x, p.y, H + 6.3, 1.9, 1.2, 0.3, math.atan2(UV(1, 0).y, UV(1, 0).x))
    info = finish("chatham_town_hall", cam=(-0.55, -1.15, 0.5), lens=45, zoom=1.0)
    lines = [info, "tower top %.2f" % ttop]
    # extra views for checking (scratch folder only)
    if EXTRA:
        sc = bpy.context.scene
        co = sc.camera
        ob = bpy.data.objects["chatham_town_hall"]
        bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        mid = sum(bb, Vector((0, 0, 0))) / 8
        size = max((a - b).length for a in bb for b in bb)
        for nm, d in (("back", (0.9, 0.9, 0.45)), ("brook", (-1.0, -0.6, 0.25)), ("whiff", (0.6, -1.0, 0.25))):
            dv = Vector(d).normalized()
            co.location = mid + dv * size * 1.6
            co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(EXTRA, "cth_%s.png" % nm)
            bpy.ops.render.render(write_still=True)
    return "\n".join(lines)


if __name__ == "__main__":
    out = []
    try:
        reset()
        kit.mat(STONE, "#cdbd98")
        kit.mat(BASE, "#a39a84")
        kit.mat(GLASS, "#1e2a33")
        out.append(build())
    except Exception:
        out.append("FAILED\n%s" % traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
