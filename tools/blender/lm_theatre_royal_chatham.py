# Former Theatre Royal (1899), High Street, Chatham: the narrow, tall High Street front in red brick and
# terracotta (ch_terracotta) with cream terracotta dressings (ch_cream): a cream arcaded ground storey of three
# arched doorways, a first-floor loggia of four arches on columns behind a balustrade, three pedimented
# second-floor windows, a cornice and balustraded parapet with a central attic and pediment, and two corner
# turrets with lead domes. Behind it, on the mapped footprint, the plain red-brick auditorium under a slate
# gable roof and the taller, flat-topped brick fly tower at the back, both with brick pilasters.
# The Gemini render is wider (two fronts); the real front is the one narrow High Street face, so the model
# keeps to the 9.3 m mapped front.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_theatre_royal_chatham.py
#      (log: tools/blender/theatre_royal_chatham.log)
# Coordinates: Blender x = game x - OX, Blender y = -(game z - OZ), z = height above Y0 (7.4 m).
import bpy, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, prism, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "theatre_royal_chatham.log")
EXTRA = os.environ.get("TRC_EXTRA", "")

# the old box builder's kit (scripts/lm_chatham.gd _theatre_royal): centre, u axis, ground - 0.3
OX, OZ, Y0 = -564.0, 714.3, 7.4
AX = Vector((0.258, -0.966)).normalized()      # game (x, z): u runs from the back to the High Street front
AY = Vector((-AX.y, AX.x))
# mapped OSM footprint "Theatre Royal" (tile -1_0, _g 77, _hw 101, _hr 143), game metres
FOOT = [(-572.5, 724.9), (-566.2, 701.3), (-558.1, 703.4), (-557.1, 703.3), (-559.3, 714.0),
        (-561.2, 720.1), (-560.0, 720.4), (-561.9, 727.7)]

RED, BRICK, DARKB = "ch_terracotta", "ch_brick_red", "ch_brick_old"
CREAM, SLATE, GLASS = "ch_cream", "ch_slate", "glass"
FRAME, DOOR, DARK, LEAD = "#efe9da", "#3d2620", "#1d1b1b", "#6c727a"
FLAT = "#4a4d52"
G = 0.3              # pavement level above Y0
FU = 12.2            # the High Street front (kit u)
VW, VE = -5.48, 3.83  # west and east ends of the front (kit v)
H_AUD = 10.4         # auditorium eaves
H_FRONT = 11.3       # top of the front's cornice
H_FLY = 13.9         # fly tower parapet
TOP = 14.6           # mapped roof top (_hr 14.3 m above the 7.7 m ground)
ROT = 0.0


def UV(u, v):
    """Blender plan point of the game kit's (u, v)."""
    g = AX * u + AY * v
    return Vector((g.x, -g.y))


def game(u, v):
    g = Vector((OX, OZ)) + AX * u + AY * v
    return (round(g.x, 2), round(g.y, 2))


def uv_of(p):
    d = Vector(p) - Vector((OX, OZ))
    return (d.dot(AX), d.dot(AY))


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


def P3(u, v, z):
    p = UV(u, v)
    return (p.x, p.y, z)


def prism_uv(key, pts, z0, z1):
    return prism(key, [tuple(UV(u, v)) for u, v in pts], z0, z1)


def bx(key, u, v, z0, su, sv, sz):
    c = UV(u, v)
    return box(key, c.x, c.y, z0, su, sv, sz, ROT)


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


def edge(pa, pb, out):
    """Wall face from kit point pa to pb whose outward normal points along kit direction `out`."""
    a, b = UV(*pa), UV(*pb)
    e = Edge(a, b)
    o = UV(*out)
    if e.n.dot(o) < 0:
        e = Edge(b, a)
    return e


def sash(e, t, z0, w, h, off=0.0, dress=CREAM, head=True):
    e.quad(FRAME, t, off + 0.02, z0 - 0.06, w + 0.12, h + 0.12)
    e.quad(GLASS, t, off + 0.035, z0, w, h)
    e.quad(FRAME, t, off + 0.045, z0 + h * 0.55, w, 0.06)
    e.quad(FRAME, t, off + 0.045, z0, 0.05, h)
    e.box(dress, t, off + 0.1, z0 - 0.2, w + 0.3, 0.2, 0.14)
    if head:
        e.box(dress, t, off + 0.08, z0 + h + 0.06, w + 0.3, 0.16, 0.2)


def front(e):
    """The High Street front. t runs along the face (0 .. 9.31), z up from Y0."""
    L_ = e.len
    tm = L_ / 2
    # brick face slab and cream ground storey
    e.box(RED, tm, 0.06, 0.0, L_, 0.12, H_FRONT)
    e.box(CREAM, tm, 0.15, 0.0, L_ + 0.04, 0.3, 4.4)
    # corner piers: rusticated cream below, brick with cream quoin bands above
    for tp in (0.5, L_ - 0.5):
        e.box(RED, tp, 0.2, 4.4, 1.0, 0.4, H_FRONT - 4.4)
        z = 4.9
        while z < H_FRONT - 0.5:
            e.box(CREAM, tp, 0.22, z, 1.04, 0.44, 0.32)
            z += 0.9
    # ground storey: three arched doorways between cream piers
    span0, span1 = 1.0, L_ - 1.0
    bays = [span0 + (span1 - span0) * (i + 0.5) / 3 for i in range(3)]
    sp = 2.9
    for i, t in enumerate(bays):
        w = 1.75
        e.quad(DARK, t, 0.31, G, w, sp - G)
        e.fan(DARK, t, 0.31, sp, w / 2, 8)
        e.quad(DOOR, t, 0.32, G, w - 0.3, 2.3)
        e.quad("#24120e", t, 0.33, G + 0.15, 0.05, 2.05)
        e.box(FRAME, t, 0.33, G + 2.3, w - 0.2, 0.05, 0.1)
        e.fan(GLASS, t, 0.32, sp, w / 2 - 0.08, 8)
        e.ring(CREAM, t, 0.33, sp, w / 2, w / 2 + 0.25, 8)
        e.box(CREAM, t, 0.36, sp + w / 2 + 0.05, 0.3, 0.12, 0.42)           # keystone
        e.box(CREAM, t, 0.5, 0.0, w + 0.6, 0.4, G + 0.15)                    # step (0.7 m out, no collision)
    for t in [span0] + [(bays[i] + bays[i + 1]) / 2 for i in range(2)] + [span1]:
        e.box(CREAM, t, 0.4, 0.0, 0.5, 0.2, sp)
        e.box(CREAM, t, 0.42, sp - 0.25, 0.62, 0.26, 0.25)                   # impost
        e.box(CREAM, t, 0.4, 0.0, 0.62, 0.24, 0.45)                          # base
    # small cartouches in the spandrels
    for t in [(bays[i] + bays[i + 1]) / 2 for i in range(2)]:
        e.fan(CREAM, t, 0.33, 3.85, 0.22, 8, full=True)
    # first-floor cornice / balcony floor
    e.box(CREAM, tm, 0.32, 4.4, L_ + 0.2, 0.64, 0.4)
    # loggia: four arches on columns behind a balustrade
    l0, l1 = 1.0, L_ - 1.0
    st = (l1 - l0) / 4
    lc = [l0 + st * (i + 0.5) for i in range(4)]
    spl = 7.2
    for t in lc:
        w = st - 0.45
        e.quad(DARK, t, 0.13, 4.8, w, spl - 4.8)
        e.fan(DARK, t, 0.13, spl, w / 2, 8)
        e.quad(GLASS, t, 0.135, 5.6, w - 0.3, spl - 5.6)
        e.fan(GLASS, t, 0.135, spl, w / 2 - 0.15, 8)
        e.ring(CREAM, t, 0.15, spl, w / 2, w / 2 + 0.2, 8)
        e.box(CREAM, t, 0.2, spl + w / 2 + 0.05, 0.26, 0.14, 0.36)
    for i in range(5):
        t = l0 + st * i
        p = e.p(t, 0.3)
        box(CREAM, p.x, p.y, 5.6, 0.42, 0.42, 0.25, e.rot)                  # plinth
        cyl(CREAM, p.x, p.y, 5.85, spl - 5.85 - 0.25, 0.15, 8, 0.13)        # column
        box(CREAM, p.x, p.y, spl - 0.25, 0.42, 0.42, 0.25, e.rot)          # capital
    for i in range(3):
        e.fan(CREAM, l0 + st * (i + 1), 0.15, 7.95, 0.22, 8, full=True)    # roundels
    # balustrade along the loggia front
    e.box(CREAM, tm, 0.45, 4.8, l1 - l0, 0.3, 0.15)
    e.box(CREAM, tm, 0.45, 5.45, l1 - l0 + 0.1, 0.34, 0.15)
    n = 22
    for i in range(n):
        e.box(CREAM, l0 + (l1 - l0) * (i + 0.5) / n, 0.45, 4.95, 0.12, 0.12, 0.5)
    # second-floor band, three pedimented windows, pilasters
    e.box(CREAM, tm, 0.18, 8.3, L_ + 0.1, 0.36, 0.4)
    for t in bays:
        e.box(CREAM, t, 0.06, 8.75, 1.4, 0.12, 2.0)
        sash(e, t, 9.0, 1.0, 1.55, off=0.12)
    for t in [(bays[i] + bays[i + 1]) / 2 for i in range(2)]:
        e.box(CREAM, t, 0.17, 8.7, 0.4, 0.1, 1.9)
    # entablature, cornice
    e.box(CREAM, tm, 0.18, 10.65, L_, 0.36, 0.3)
    e.box(CREAM, tm, 0.3, 10.95, L_ + 0.4, 0.7, H_FRONT - 10.95)
    # parapet: balustrades either side of the central attic
    a0, a1 = tm - 2.05, tm + 2.05
    for s0, s1 in ((1.0, a0), (a1, L_ - 1.0)):
        sm = (s0 + s1) / 2
        e.box(CREAM, sm, 0.1, H_FRONT, s1 - s0, 0.32, 0.15)
        e.box(CREAM, sm, 0.1, H_FRONT + 0.75, s1 - s0, 0.38, 0.15)
        k = int((s1 - s0) / 0.3)
        for i in range(k):
            e.box(CREAM, s0 + (s1 - s0) * (i + 0.5) / k, 0.1, H_FRONT + 0.15, 0.12, 0.12, 0.6)
    # central attic with a round window, pediment and finials
    e.box(RED, tm, 0.0, H_FRONT, a1 - a0, 0.5, 1.6)
    e.box(CREAM, a0 + 0.2, 0.08, H_FRONT, 0.4, 0.66, 1.6)
    e.box(CREAM, a1 - 0.2, 0.08, H_FRONT, 0.4, 0.66, 1.6)
    e.fan(CREAM, tm, 0.26, H_FRONT + 0.8, 0.62, 12, full=True)
    e.fan(GLASS, tm, 0.28, H_FRONT + 0.8, 0.44, 12, full=True)
    e.box(CREAM, tm, 0.08, H_FRONT + 1.6, a1 - a0 + 0.3, 0.7, 0.2)
    e.gable(CREAM, tm, a1 - a0 + 0.3, H_FRONT + 1.8, 0.95, -0.25, 0.43)
    for t in (a0 + 0.2, a1 - 0.2):
        p = e.p(t, 0.08)
        cyl(CREAM, p.x, p.y, H_FRONT + 1.8, 0.4, 0.17, 6, 0.05)
    p = e.p(tm, 0.1)
    cyl(CREAM, p.x, p.y, H_FRONT + 2.7, 0.45, 0.16, 6, 0.04)
    # corner turrets with lead domes
    for tp in (0.5, L_ - 0.5):
        c = e.p(tp, -0.15)
        cyl(CREAM, c.x, c.y, H_FRONT, 1.05, 0.55, 8)
        cyl(CREAM, c.x, c.y, H_FRONT + 1.05, 0.15, 0.64, 8)
        zz = H_FRONT + 1.2
        for h, r0, r1 in ((0.35, 0.56, 0.52), (0.35, 0.52, 0.38), (0.3, 0.38, 0.12)):
            cyl(LEAD, c.x, c.y, zz, h, r0, 10, r1)
            zz += h
        cyl(DARK, c.x, c.y, zz, 0.55, 0.035, 5)
    return bays


def side(e, t0, t1, segs, aud_h, fly_t0=None):
    """A plain brick side: pilasters, a dentil band under the eaves and windows. `segs`: list of
    (t_start, t_end, top, kind) stretches."""
    for (s0, s1, top, kind) in segs:
        n = max(1, int(round((s1 - s0) / 3.2)))
        step = (s1 - s0) / n
        for i in range(n + 1):
            t = s0 + step * i
            if t < 0.3 or t > e.len - 0.3:
                continue
            e.box(BRICK, t, 0.1, 0.0, 0.55, 0.2, top - 0.35)
        if kind != "front":
            e.box(DARKB, (s0 + s1) / 2, 0.12, top - 0.6, s1 - s0, 0.24, 0.3)
            e.box(DARKB, (s0 + s1) / 2, 0.08, 0.0, s1 - s0, 0.16, 0.8)
        for i in range(n):
            t = s0 + step * (i + 0.5)
            if kind == "aud":
                sash(e, t, 2.0, 0.9, 1.6, dress=DARKB)
                sash(e, t, 6.2, 0.9, 1.8, dress=DARKB)
            elif kind == "fly":
                sash(e, t, 9.6, 0.8, 1.4, dress=DARKB)
                if i == 0:
                    e.quad(DOOR, t, 0.17, G, 1.6, 2.3)
                    e.box(DARKB, t, 0.08, G + 2.35, 1.9, 0.16, 0.25)
            elif kind == "front":
                sash(e, t, 1.6, 0.9, 1.8, dress=CREAM)
                sash(e, t, 5.6, 0.9, 1.8, dress=CREAM)
                sash(e, t, 9.0, 0.9, 1.4, dress=CREAM)


def build():
    uv = [uv_of(p) for p in FOOT]
    A, B, C, D, Ee, F, Gp, Hh = uv
    # the front is set square on the kit's front line (corners within 0.25 m of the mapped ones)
    Bq, Dq = (FU, VW), (FU, VE)
    ev = lambda u: Dq[1] + (FU - u) / (FU - Ee[0]) * (Ee[1] - Dq[1])     # east wall v (front part)
    UF = 8.0          # back of the front block
    UB = F[0]         # front of the fly tower (where the mapped outline steps out)
    foot = [A, Bq, Dq, Ee, F, Gp, Hh]
    # masses: auditorium + front block to the eaves, front wall to the cornice, fly tower
    prism_uv(BRICK, [(UB, VW), (UF, VW), (UF, ev(UF)), Ee, F], 0.0, H_AUD)
    prism_uv(RED, [(UF, VW), Bq, Dq, (UF, ev(UF))], 0.0, H_FRONT)
    prism_uv(FLAT, [(UF + 0.2, VW + 0.2), (FU - 0.3, VW + 0.2), (FU - 0.3, ev(FU - 0.3) - 0.2), (UF + 0.2, ev(UF + 0.2) - 0.2)], H_FRONT, H_FRONT + 0.05)
    fly = [A, (UB, VW), F, Gp, Hh]
    prism_uv(BRICK, fly, 0.0, H_FLY - 0.3)
    prism_uv(DARKB, fly, H_FLY - 0.3, H_FLY)
    # fly tower: flat roof inside the parapet, low slate ridge across it, vents
    vm = (VW + Hh[1]) / 2
    um = (A[0] + UB) / 2
    ins = 0.35
    prism_uv(FLAT, [(A[0] + ins, VW + ins), (UB - ins, VW + ins), (UB - ins, Hh[1] - ins), (A[0] + ins, Hh[1] - ins)], H_FLY - 0.3, H_FLY - 0.15)
    r0, r1 = A[0] + 0.6, UB - 0.6
    w0, w1 = VW + 0.6, Hh[1] - 0.6
    solid(SLATE, [P3(r0, w0, H_FLY - 0.2), P3(r1, w0, H_FLY - 0.2), P3(um, w0, TOP),
                  P3(r0, w1, H_FLY - 0.2), P3(r1, w1, H_FLY - 0.2), P3(um, w1, TOP)],
          [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
    for v in (VW + 2.2, Hh[1] - 2.2):
        bx(DARKB, um, v, H_FLY - 0.2, 1.0, 1.0, 1.1)
        bx(FLAT, um, v, H_FLY + 0.9, 1.3, 1.3, 0.15)
    # auditorium slate gable roof, ridge along u, from the fly tower to behind the front parapet
    rv0, rv1 = VW - 0.25, 4.65
    rvm = (rv0 + rv1) / 2
    ru0, ru1 = UB, UF + 0.1
    rz = 13.75
    solid(SLATE, [P3(ru0, rv0, H_AUD - 0.15), P3(ru1, rv0, H_AUD - 0.15), P3(ru1, rvm, rz),
                  P3(ru0, rv1, H_AUD - 0.15), P3(ru1, rv1, H_AUD - 0.15), P3(ru0, rvm, rz)],
          [(0, 1, 4, 3), (0, 1, 2, 5), (3, 4, 2, 5), (0, 3, 5), (1, 4, 2)])
    # brick gable on the back of the front block, closing the roof
    solid(RED, [P3(UF, rv0 + 0.1, H_AUD - 0.1), P3(UF, rv1 - 0.1, H_AUD - 0.1), P3(UF, rvm, rz - 0.05),
                P3(UF + 0.35, rv0 + 0.1, H_AUD - 0.1), P3(UF + 0.35, rv1 - 0.1, H_AUD - 0.1), P3(UF + 0.35, rvm, rz - 0.05)],
          [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
    prism_uv(CREAM, [(UF - 0.05, rvm - 0.25), (UF + 0.4, rvm - 0.25), (UF + 0.4, rvm + 0.25), (UF - 0.05, rvm + 0.25)], rz - 0.1, rz + 0.25)
    # ridge cresting and roof vents (ventilators over the auditorium)
    beam(DARKB, P3(ru0, rvm, rz), P3(ru1, rvm, rz), 0.18, 0.18)
    for u in (-0.5, 4.0):
        p = UV(u, rvm)
        box(LEAD, p.x, p.y, rz - 0.1, 0.9, 0.9, 0.8, math.atan2(UV(1, 0).y, UV(1, 0).x))
        box(DARK, p.x, p.y, rz + 0.7, 1.15, 1.15, 0.12, math.atan2(UV(1, 0).y, UV(1, 0).x))
    # High Street front
    fe = edge(Dq, Bq, (1, 0))
    front(fe)
    # west side (Manor Road): front block, auditorium, fly tower
    we = edge(A, Bq, (0, -1))
    tw = lambda u: (Vector(UV(u, VW)) - we.a).dot(we.d)
    st = sorted([tw(UF), tw(UB)])
    segs = []
    tf0, tf1 = sorted([tw(UF), tw(FU)])
    ta0, ta1 = sorted([tw(UB), tw(UF)])
    tl0, tl1 = sorted([tw(A[0]), tw(UB)])
    segs.append((ta0, ta1, H_AUD, "aud"))
    segs.append((tl0, tl1, H_FLY, "fly"))
    segs.append((tf0, tf1 - 1.0, H_AUD, "front") if tw(FU) > tw(UF) else (tf0 + 1.0, tf1, H_AUD, "front"))
    side(we, 0, we.len, segs, H_AUD)
    # cream bands round the corner onto the front block's west return
    for z, h in ((4.4, 0.4), (8.3, 0.4), (10.65, 0.3), (H_FRONT - 0.05, 0.2)):
        we.box(CREAM, (tf0 + tf1) / 2, 0.1, z, tf1 - tf0, 0.2, h)
    for e_ in (edge(Dq, (UF, ev(UF)), (0, 1)), edge((UF, VW), (UF, ev(UF)), (-1, 0))):
        e_.box(CREAM, e_.len / 2, 0.08, H_FRONT - 0.05, e_.len, 0.16, 0.2)
    # east side: open only behind the neighbouring shop (u < 1.5)
    e1 = edge(Ee, F, (0, 1))
    side(e1, 0, e1.len, [(0, e1.len, H_AUD, "aud")], H_AUD)
    e2 = edge(Gp, Hh, (0, 1))
    side(e2, 0, e2.len, [(0, e2.len, H_FLY, "fly")], H_FLY)
    # rear of the fly tower: scenery dock door, small windows
    re = edge(Hh, A, (-1, 0))
    for t in (0.4, re.len / 2, re.len - 0.4):
        re.box(BRICK, t, 0.1, 0.0, 0.6, 0.2, H_FLY - 0.35)
    re.box(DARKB, re.len / 2, 0.12, H_FLY - 0.6, re.len, 0.24, 0.3)
    re.box(DARKB, re.len / 2, 0.08, 0.0, re.len, 0.16, 0.8)
    re.quad("#4b3a33", re.len * 0.3, 0.17, G, 2.8, 4.4)
    re.box(DARKB, re.len * 0.3, 0.1, G + 4.4, 3.2, 0.2, 0.35)
    for t in (re.len * 0.3, re.len * 0.72):
        sash(re, t, 9.4, 0.8, 1.4, dress=DARKB)
    re.quad(DOOR, re.len * 0.72, 0.17, G, 1.1, 2.2)
    cd = UV(1.0, -0.75)
    info = finish("theatre_royal_chatham", cam=(cd.x, cd.y, 0.6), lens=45, zoom=1.0)
    lines = [info, "foot " + ", ".join("%.1f, %.1f" % game(*p) for p in foot)]
    lines.append("uv " + "; ".join("(%.2f, %.2f)" % p for p in uv))
    if EXTRA:
        sc = bpy.context.scene
        co = sc.camera
        ob = bpy.data.objects["theatre_royal_chatham"]
        bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        mid = sum(bb, Vector((0, 0, 0))) / 8
        size = max((a - b).length for a in bb for b in bb)
        for nm, d in (("front", tuple(UV(1, 0.15)) + (0.25,)), ("west", tuple(UV(0.4, -1)) + (0.35,)),
                      ("back", tuple(UV(-1, 0.6)) + (0.5,))):
            dv = Vector(d).normalized()
            co.location = mid + dv * size * 1.5
            co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(EXTRA, "trc_%s.png" % nm)
            bpy.ops.render.render(write_still=True)
    return "\n".join(lines)


if __name__ == "__main__":
    out = []
    try:
        reset()
        kit.mat(RED, "#b4563c")
        kit.mat(CREAM, "#e8dfc6")
        kit.mat(GLASS, "#1e2a33")
        out.append(build())
    except Exception:
        out.append("FAILED\n%s" % traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
