# Royal Engineers Museum, Brompton (Ravelin Building, 1905; built as the School of Electrical Engineering).
# Two tall storeys of bright red brick banded with white stone ("streaky bacon"), stone pilaster strips
# between the bays, cornice and parapet; on the east (entrance) front two tall banded towers with white
# domes flank a centre with a columned porch, a balustraded balcony and a great arched window; smaller
# domed turrets stand at the corners. Slate roof ranges round a glazed central hall.
# Built on the mapped OpenStreetMap footprint "Ravelin Building" (data/tiles/t_0_-1.json): ground 31.7 m,
# walls 9.8 m, roof 11.7 m above ground. Orientation from LmMaritime._re_museum (u north along the
# entrance front, +v out of it, eastwards).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_re_museum.py
# (log: tools/blender/re_museum.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, prism, finish, reset

LOG = os.path.join(kit.HERE, "re_museum.log")

OX, OZ = 559.0, -241.85          # centre of the entrance front (old box builder's kit centre)
GROUND = 31.7
SUNK = 0.3
Y0 = GROUND - SUNK               # walls start 0.3 m below the mapped ground so they never float
# mapped footprint (game x, z), first point = SKIP point; the closing duplicate is left out
FOOT = [(513.8, -285.1), (518.5, -283.2), (520.6, -288.0), (565.8, -269.0), (559.3, -253.9), (563.4, -252.2),
        (554.6, -231.5), (550.0, -233.4), (543.5, -218.1), (499.1, -236.8), (501.1, -241.6), (496.1, -243.7),
        (511.4, -279.5)]

BRICK, STONE, BASE = "ch_brick_red", "ch_cream", "ch_ashlar_base"
SLATE, LEAD, GLASS, WHITE = "ch_slate", "#50555a", "glass", "#efece4"
DOME, DOOR, DARK = "#e4e3dd", "#3b2a22", "#2a2826"

WALL = 9.8 + SUNK                # top of parapet above Y0
EAVE = WALL + 0.15               # roof starts above the coping
RIDGE = 11.7 + SUNK + 0.25       # mapped roof height (slate ridge line)

_n = math.hypot(0.401, 0.915)
AX = (0.401 / _n, -0.915 / _n)   # game (x, z) direction of u (north along the front)
AY = (-AX[1], AX[0])             # game direction of v (east, out of the entrance front)
E = Vector((AX[0], -AX[1]))      # the same in Blender plan
F = Vector((AY[0], -AY[1]))
ROT = math.atan2(E.y, E.x)


def local(g):
    dx, dz = g[0] - OX, g[1] - OZ
    return Vector((dx * AX[0] + dz * AX[1], dx * AY[0] + dz * AY[1]))


def P(u, v):
    q = E * u + F * v
    return (q.x, q.y)


def vecB(t):
    return E * t[0] + F * t[1]


def B(key, u, v, z0, su, sv, sz):
    x, y = P(u, v)
    return box(key, x, y, z0, su, sv, sz, ROT)


def fix_normals(ob, up=False):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    if up:
        bm.normal_update()
        for f in bm.faces:
            if f.normal.z < 0:
                f.normal_flip()
    else:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def polyL(key, verts, faces, closed=True, up=False):
    ob = poly(key, [(*P(u, v), z) for u, v, z in verts], faces)
    if closed or up:
        fix_normals(ob, up)
    return ob


# ---------------------------------------------------------------- outline and faces
def area(pts):
    return sum(pts[i].x * pts[(i + 1) % len(pts)].y - pts[(i + 1) % len(pts)].x * pts[i].y for i in range(len(pts))) / 2


LP = [local(g) for g in FOOT]
if area(LP) < 0:
    LP.reverse()


class Edge:
    def __init__(self, a, b):
        self.a, self.b = Vector(a), Vector(b)
        d = self.b - self.a
        self.L = d.length
        self.t = d / self.L
        self.n = Vector((self.t.y, -self.t.x))     # outward for a counter-clockwise (u, v) outline

    def pt(self, s, d=0.0):
        return self.a + self.t * s + self.n * d

    def s_of(self, u):
        return (u - self.a.x) / self.t.x


def offset(pts, d):
    """Outline moved d outwards (negative: inwards), corners mitred."""
    out = []
    m = len(pts)
    for i in range(m):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % m]
        e0, e1 = Edge(p0, p1), Edge(p1, p2)
        a0, a1 = p0 + e0.n * d, p1 + e1.n * d
        cr = e0.t.x * e1.t.y - e0.t.y * e1.t.x
        if abs(cr) < 1e-3:
            out.append(p1 + e1.n * d)
            continue
        w = a1 - a0
        k = (w.x * e1.t.y - w.y * e1.t.x) / cr
        out.append(a0 + e0.t * k)
    return out


def ring(key, pts, d, z0, z1):
    return prism(key, [P(q.x, q.y) for q in offset(pts, d)], z0, z1)


def panel(key, e, s0, s1, z0, z1, d):
    """Flat panel on a face, d proud of it, facing out."""
    a, b = e.pt(s0, d), e.pt(s1, d)
    v = [(a.x, a.y, z0), (b.x, b.y, z0), (b.x, b.y, z1), (a.x, a.y, z1)]
    w = [Vector((*P(x, y), z)) for x, y, z in v]
    nn = (w[1] - w[0]).cross(w[3] - w[0])
    out = vecB(e.n)
    if nn.x * out.x + nn.y * out.y < 0:
        v.reverse()
    return polyL(key, v, [(0, 1, 2, 3)], closed=False)


def fan(key, e, pts_sz, d):
    """Convex flat polygon on a face from (s, z) points, d proud, facing out."""
    v = [(*e.pt(s, d), z) for s, z in pts_sz]
    w = [Vector((*P(x, y), z)) for x, y, z in v]
    nn = (w[1] - w[0]).cross(w[2] - w[0])
    out = vecB(e.n)
    if nn.x * out.x + nn.y * out.y < 0:
        v.reverse()
    return polyL(key, v, [tuple(range(len(v)))], closed=False)


def ebox(key, e, s, d, z0, w, depth, h):
    c = e.pt(s, d + depth / 2)
    tb = vecB(e.t)
    return box(key, *P(c.x, c.y), z0, w, depth, h, math.atan2(tb.y, tb.x))


def win(e, s, z0, w, h, d=0.0):
    panel(GLASS, e, s - w / 2, s + w / 2, z0, z0 + h, d + 0.02)
    t = 0.1
    panel(WHITE, e, s - w / 2, s - w / 2 + t, z0, z0 + h, d + 0.06)
    panel(WHITE, e, s + w / 2 - t, s + w / 2, z0, z0 + h, d + 0.06)
    panel(WHITE, e, s - w / 2, s + w / 2, z0 + h - t, z0 + h, d + 0.06)
    panel(WHITE, e, s - w / 2, s + w / 2, z0, z0 + t, d + 0.06)
    if w > 1.1:
        panel(WHITE, e, s - 0.04, s + 0.04, z0, z0 + h, d + 0.055)
    panel(WHITE, e, s - w / 2, s + w / 2, z0 + h * 0.5 - 0.05, z0 + h * 0.5 + 0.05, d + 0.065)


def rect_edges(cu, cv, su, sv):
    c = [Vector((cu - su / 2, cv - sv / 2)), Vector((cu + su / 2, cv - sv / 2)),
         Vector((cu + su / 2, cv + sv / 2)), Vector((cu - su / 2, cv + sv / 2))]
    return [Edge(c[i], c[(i + 1) % 4]) for i in range(4)]     # -v side, +u side, +v side, -u side


def dome(x, y, z0, r, verts=12):
    angs = [0, 28, 55, 76, 90]
    for i in range(len(angs) - 1):
        a0, a1 = math.radians(angs[i]), math.radians(angs[i + 1])
        r0, r1 = r * math.cos(a0), max(r * math.cos(a1), 0.02)
        cyl(DOME, x, y, z0 + r * math.sin(a0), r * (math.sin(a1) - math.sin(a0)), r0, verts, r1)


# storeys: (sill, height) of the window rows; stone bands (z0, z1, proud)
ROWS = [(1.5, 2.5), (5.4, 2.7)]
BANDS = [(1.38, 1.5, 0.05), (2.68, 2.82, 0.05), (4.0, 4.12, 0.05), (4.5, 4.85, 0.1),
         (5.28, 5.4, 0.05), (6.69, 6.81, 0.05), (8.1, 8.22, 0.05), (9.15, 9.5, 0.2)]


def tower_bands(cu, cv, su, sv, top, extra):
    for z0, z1, d in BANDS + extra:
        if z1 <= top:
            B(STONE, cu, cv, z0, su + 2 * d, sv + 2 * d, z1 - z0)


def turret(cu, cv, front):
    s, h = 3.2, 13.6
    B(BRICK, cu, cv, -0.5, s, s, h + 0.5)
    B(BASE, cu, cv, -0.5, s + 0.12, s + 0.12, 1.4)
    tower_bands(cu, cv, s, s, h, [(10.9, 11.05, 0.05), (12.2, 12.35, 0.05)])
    B(STONE, cu, cv, h, s + 0.4, s + 0.4, 0.3)
    for e in rect_edges(cu, cv, s, s):
        win(e, e.L / 2, 10.6, 0.7, 1.9, 0.0)
        for k in (-1, 1):
            panel(STONE, e, e.L / 2 + k * (s / 2 - 0.35) - 0.25, e.L / 2 + k * (s / 2 - 0.35) + 0.25, 9.5, h, 0.04)
    x, y = P(cu, cv)
    cyl(BRICK, x, y, h + 0.3, 0.8, 1.25, 10)
    cyl(STONE, x, y, h + 1.1, 0.18, 1.45, 10)
    dome(x, y, h + 1.28, 1.35, 10)
    cyl(DARK, x, y, h + 2.6, 1.0, 0.05, 4)


def tower(cu):
    su = sv = 5.3
    cv = 0.35 - sv / 2
    h = 17.6
    B(BRICK, cu, cv, -0.5, su, sv, h + 0.5)
    B(BASE, cu, cv, -0.5, su + 0.12, sv + 0.12, 1.4)
    tower_bands(cu, cv, su, sv, h, [(10.9, 11.05, 0.05), (12.6, 12.75, 0.05), (13.6, 13.75, 0.05),
                                    (15.9, 16.05, 0.05), (16.7, 16.85, 0.05)])
    B(STONE, cu, cv, h, su + 0.5, sv + 0.5, 0.4)
    eds = rect_edges(cu, cv, su, sv)
    front = eds[2]
    side = eds[1] if cu > 0 else eds[3]
    inner = eds[3] if cu > 0 else eds[1]
    # stone pilaster strips at the tower corners, full height
    for e in (front, side, inner):
        for k in (0.35, e.L - 0.35):
            panel(STONE, e, k - 0.3, k + 0.3, 1.0, h, 0.06)
    # windows: pairs on the front, singles above the roofs on the sides
    for z0, hh in ROWS + [(10.9, 2.0)]:
        for k in (-1, 1):
            win(front, front.L / 2 + k * 0.62, z0, 0.95, hh)
    win(front, front.L / 2, 13.85, 1.4, 1.9)
    for e in (side, inner):
        win(e, e.L / 2, 10.9, 1.2, 2.0)
        win(e, e.L / 2, 13.85, 1.2, 1.9)
    for z0, hh in ROWS:
        win(side, side.L / 2, z0, 1.3, hh)
    # crenellated corner piers round the drum
    for a in (-1, 1):
        for b in (-1, 1):
            B(BRICK, cu + a * (su / 2 - 0.35), cv + b * (sv / 2 - 0.35), h + 0.4, 0.7, 0.7, 0.9)
            B(STONE, cu + a * (su / 2 - 0.35), cv + b * (sv / 2 - 0.35), h + 1.3, 0.85, 0.85, 0.15)
    x, y = P(cu, cv)
    cyl(BRICK, x, y, h + 0.4, 1.3, 1.95, 12)
    cyl(STONE, x, y, h + 1.7, 0.2, 2.15, 12)
    dome(x, y, h + 1.9, 2.0, 12)
    cyl(DARK, x, y, h + 3.8, 1.5, 0.06, 4)
    cyl(DOME, x, y, h + 4.0, 0.2, 0.14, 6)


def build():
    reset()
    m = len(LP)
    # drop the colinear point (P12 on the back wall) for the faces
    pts = [p for i, p in enumerate(LP)
           if abs(Edge(LP[i - 1], p).t.x * Edge(p, LP[(i + 1) % m]).t.y - Edge(LP[i - 1], p).t.y * Edge(p, LP[(i + 1) % m]).t.x) > 1e-2]
    # body, plinth, bands, cornice and coping round the whole outline
    prism(BRICK, [P(q.x, q.y) for q in pts], -0.5, WALL)
    ring(BASE, pts, 0.06, -0.5, 1.0)
    ring(STONE, pts, 0.09, 0.95, 1.08)
    for z0, z1, d in BANDS:
        ring(STONE, pts, d, z0, z1)
    ring(STONE, pts, 0.1, WALL, WALL + 0.15)

    edges = [Edge(pts[i], pts[(i + 1) % len(pts)]) for i in range(len(pts))]
    # identify faces by where they are
    def find(fn):
        return [e for e in edges if fn(e)]

    T = 3.45   # room left at a corner turret
    plan = []
    for e in edges:
        mid = (e.a + e.b) / 2
        if e.L < 3.0:
            continue
        if abs(e.n.x) > 0.9 and abs(mid.x) > 25:                   # north and south ends
            plan.append((e, T, T))
        elif e.n.y > 0.9 and abs(mid.x) > 12:                      # entrance front wings
            plan.append((e, T, 0.9) if (e.a.x > 0) else (e, 0.9, T))
        elif e.n.y < -0.9 and e.L > 30:                            # back
            plan.append((e, 1.2, 1.2))
        elif abs(e.n.x) > 0.9 and mid.y < -54 and e.L > 4.5:       # sides of the back range
            plan.append((e, 1.4, 1.4))
    for e, m0, m1 in plan:
        span = e.L - m0 - m1
        n = max(1, int(round(span / 3.7)))
        bay = span / n
        for i in range(n + 1):
            s = m0 + i * bay
            panel(STONE, e, s - 0.22, s + 0.22, 1.08, 9.15, 0.07)
        for i in range(n):
            s = m0 + (i + 0.5) * bay
            for z0, hh in ROWS:
                win(e, s, z0, min(1.6, bay * 0.5), hh)
    # stone quoin strips on every outside corner
    for e in edges:
        for s in (0.3, e.L - 0.3):
            if e.L > 1.0:
                panel(STONE, e, s - 0.3, s + 0.3, 1.08, 9.15, 0.075)

    # ---- roofs: slate ranges round the main block, lead flat and glazed lantern over the central hall
    main = [local(FOOT[9]), local(FOOT[2]), local(FOOT[3]), local(FOOT[8])]
    if area(main) < 0:
        main.reverse()
    r0, r1, r2 = offset(main, -0.45), offset(main, -5.0), offset(main, -9.6)
    vv, ff = [], []
    for q in r0:
        vv.append((q.x, q.y, EAVE))
    for q in r1:
        vv.append((q.x, q.y, RIDGE))
    for q in r2:
        vv.append((q.x, q.y, EAVE))
    for i in range(4):
        j = (i + 1) % 4
        ff.append((i, j, 4 + j, 4 + i))
        ff.append((4 + i, 4 + j, 8 + j, 8 + i))
    polyL(SLATE, vv, ff, closed=False, up=True)
    # ridge capping
    for i in range(4):
        a, b = r1[i], r1[(i + 1) % 4]
        polyL(LEAD, [(a.x, a.y, RIDGE + 0.06), (b.x, b.y, RIDGE + 0.06), (b.x, b.y, RIDGE - 0.1), (a.x, a.y, RIDGE - 0.1)],
              [(0, 1, 2, 3)], closed=False)
    polyL(LEAD, [(q.x, q.y, WALL + 0.17) for q in r2], [(0, 1, 2, 3)], closed=False, up=True)
    # lead flats behind the parapet over the back range and the entrance block
    for ids in ((11, 0, 1, 10), (7, 4, 5, 6)):
        q4 = [local(FOOT[i]) for i in ids]
        if area(q4) < 0:
            q4.reverse()
        polyL(LEAD, [(q.x, q.y, WALL + 0.17) for q in offset(q4, -0.25)], [(0, 1, 2, 3)], closed=False, up=True)
    l0, l1 = offset(main, -14.5), offset(main, -18.5)
    vv = [(q.x, q.y, WALL + 0.19) for q in l0] + [(q.x, q.y, RIDGE - 0.2) for q in l1]
    ff = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)] + [(4, 5, 6, 7)]
    polyL(GLASS, vv, ff, closed=False, up=True)
    # glazing ribs on the lantern
    for i in range(4):
        a, b = l0[i], l1[i]
        kit.beam(DARK, (*P(a.x, a.y), WALL + 0.2), (*P(b.x, b.y), RIDGE - 0.19), 0.08)
    # chimney stacks astride the ridges
    for cu, cv in ((-17, -9.7), (17, -9.7), (-17, -48.3), (17, -48.3), (-23.3, -29), (22.3, -29)):
        B(BRICK, cu, cv, EAVE + 0.5, 1.0, 2.0, RIDGE + 1.6 - EAVE - 0.5)
        B(STONE, cu, cv, RIDGE + 1.6, 1.25, 2.25, 0.22)

    # ---- entrance front
    fr = [e for e in edges if e.n.y > 0.9 and abs((e.a.x + e.b.x) / 2) < 3][0]
    S = lambda u: fr.s_of(u)
    for k in (-1, 1):
        tower(k * 8.6)
    # door with stone surround and fanlight
    # (the mapped ground is z = SUNK; the door sill and top step stand 0.45 m above it)
    panel(STONE, fr, S(1.5), S(-1.5), 0.0, 3.85, 0.05)
    panel(DOOR, fr, S(0.85), S(-0.85), SUNK + 0.45, 2.85, 0.09)
    fan(GLASS, fr, [(S(0.85 * math.cos(math.pi * i / 6)), 2.9 + 0.85 * math.sin(math.pi * i / 6)) for i in range(7)], 0.09)
    # porch on four columns carrying the balcony, standing on the top step
    for u in (-3.3, -1.5, 1.5, 3.3):
        x, y = P(u, 2.35)
        cyl(STONE, x, y, SUNK + 0.4, 0.4, 0.4, 8)
        cyl(STONE, x, y, SUNK + 0.8, 3.6 - SUNK - 0.8, 0.26, 8)
        cyl(STONE, x, y, 3.6, 0.2, 0.36, 8)
    B(STONE, 0, 1.35, 3.8, 7.9, 2.75, 0.6)
    B(STONE, 0, 1.35, 4.4, 8.2, 3.0, 0.15)
    for z0, ht in ((4.55, 0.1), (5.3, 0.12)):
        B(STONE, 0, 2.72, z0, 8.2, 0.3, ht)
        for k in (-1, 1):
            B(STONE, k * 3.95, 1.35, z0, 0.3, 2.8, ht)
    for i in range(13):
        B(STONE, -3.6 + i * 0.6, 2.72, 4.65, 0.14, 0.14, 0.65)
    for k in (-1, 1):
        B(STONE, k * 3.95, 2.72, 4.55, 0.38, 0.38, 0.95)
    # steps: three risers of 0.15 m up from the mapped ground (z = SUNK) to the door sill
    for i, (dv, ht) in enumerate(((3.9, SUNK + 0.45), (4.25, SUNK + 0.3), (4.6, SUNK + 0.15))):
        B(STONE, 0, dv / 2, -0.5, 8.8 + 0.8 * i, dv, ht + 0.5)
    # windows each side of the porch, the great arched window above
    for k in (-1, 1):
        for z0, hh in ROWS:
            win(fr, S(k * 4.75), z0, 1.3, hh)
        panel(STONE, fr, S(k * 5.95) - 0.25, S(k * 5.95) + 0.25, 1.08, 9.15, 0.07)
    zc, r = 7.0, 2.1
    panel(GLASS, fr, S(r), S(-r), 5.4, zc, 0.03)
    fan(GLASS, fr, [(S(r * math.cos(math.pi * i / 10)), zc + r * math.sin(math.pi * i / 10)) for i in range(11)], 0.03)
    for i in range(10):
        a0, a1 = math.pi * i / 10, math.pi * (i + 1) / 10
        pts_a = [(S(r * math.cos(a0)), zc + r * math.sin(a0)), (S((r + 0.4) * math.cos(a0)), zc + (r + 0.4) * math.sin(a0)),
                 (S((r + 0.4) * math.cos(a1)), zc + (r + 0.4) * math.sin(a1)), (S(r * math.cos(a1)), zc + r * math.sin(a1))]
        fan(STONE, fr, pts_a, 0.07)
    fan(STONE, fr, [(S(0.3), zc + r - 0.05), (S(-0.3), zc + r - 0.05), (S(-0.22), zc + r + 0.55), (S(0.22), zc + r + 0.55)], 0.1)
    for u in (-1.4, -0.47, 0.47, 1.4):
        h = math.sqrt(max(r * r - u * u, 0))
        panel(WHITE, fr, S(u) - 0.05, S(u) + 0.05, 5.4, zc + h, 0.07)
    panel(WHITE, fr, S(r), S(-r), zc - 0.06, zc + 0.06, 0.08)
    for k in (-1, 1):
        panel(STONE, fr, S(k * (r + 0.4)) - 0.2 * k, S(k * (r + 0.4)) + 0.2 * k, 5.3, zc, 0.07)
    # raised centre parapet with a stone pediment and crest
    B(BRICK, 0, -0.45, WALL, 7.8, 0.8, 1.2)
    B(STONE, 0, -0.45, WALL + 1.2, 8.2, 1.0, 0.18)
    polyL(STONE, [(-2.6, -0.1, WALL + 1.38), (2.6, -0.1, WALL + 1.38), (0, -0.1, WALL + 2.4),
                  (-2.6, -0.8, WALL + 1.38), (2.6, -0.8, WALL + 1.38), (0, -0.8, WALL + 2.4)],
          [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
    for k in (-1, 1):
        B(STONE, k * 3.9, -0.45, WALL + 1.38, 0.45, 0.45, 0.55)

    # corner turrets: two on the entrance front, two at the back corners
    c3, c8, c2, c9 = local(FOOT[3]), local(FOOT[8]), local(FOOT[2]), local(FOOT[9])
    turret(c3.x + 0.15 - 1.6, c3.y + 0.15 - 1.6, True)
    turret(c8.x - 0.15 + 1.6, c8.y + 0.15 - 1.6, True)
    turret(c2.x + 0.15 - 1.6, c2.y - 0.15 + 1.6, False)
    turret(c9.x - 0.15 + 1.6, c9.y - 0.15 + 1.6, False)

    cam = os.environ.get("RE_CAM")
    if cam:
        cam = tuple(float(c) for c in cam.split(","))
    else:
        d = F * 0.85 + E * 0.55
        cam = (d.x, d.y, 0.42)
    return finish("re_museum", cam=cam, lens=50, zoom=float(os.environ.get("RE_ZOOM", "1")))


try:
    info = build()
    with open(LOG, "w") as f:
        f.write("%s\nE=(%.4f,%.4f) F=(%.4f,%.4f)\nDONE\n" % (info, E.x, E.y, F.x, F.y))
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
