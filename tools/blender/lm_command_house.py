# The Command House, Gun Wharf, Chatham (1719, the Ordnance storekeeper's house, now a riverside pub).
# Old red brick, a two-storey centre block over a raised basement with a tall hipped clay-tile roof, attic
# dormers and end stacks; lower two-storey hipped wings either side and a flat-roofed back range; white
# sashes, a white pedimented doorcase up steps, and a paved river terrace with a low brick wall (front, -v).
# Built on the mapped OpenStreetMap footprint (data/tiles/t_-1_0.json "The Command House"): ground 4.3 m,
# walls 6.1 m, roof 11.4 m above ground. Look from the Gemini render (docs/gemini/landmarks/command_house.png),
# toned down to the real building's height (the render has three storeys and a parapet; the mapped roof
# height only leaves room for two storeys and a roof).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_command_house.py
# (log: tools/blender/command_house.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, prism, beam, cyl, finish, reset

LOG = os.path.join(kit.HERE, "command_house.log")

# origin = the old box builder's kit centre; Y0 = mapped ground 4.3 m less 0.3 m (as the builder)
OX, OZ, Y0 = -434.9, 308.4, 4.0
# the builder's axes: u along the river front (towards the south-west end), v across (front = -v)
AXg = Vector((-0.447, -0.894)).normalized()
AYg = Vector((-AXg.y, AXg.x))
# mapped footprint (game x, z)
FOOT = [(-440.8, 293.7), (-430.9, 313.7), (-428.0, 311.9), (-420.6, 315.9), (-419.5, 317.6),
        (-436.4, 326.9), (-450.6, 298.5)]

BRICK, BRICK2, STONE, WHITE = "ch_brick_old", "ch_brick_red", "ch_greystone", "#f2efe6"
TILE, LEAD, GLASS, RUBBED, DOOR, IRON = "ch_tile", "#5b6066", "#1b2228", "#a4503a", "#24302a", "#1e1f21"
PAVE, POT = "ch_paving", "#a5512f"


def L(g):
    d = Vector(g) - Vector((OX, OZ))
    return Vector((d.dot(AXg), d.dot(AYg)))


# The game's LIDAR ground (data/terrain, as scripts/terrain.gd). The site rises steeply behind the
# house (about 0.4 m above Y0 at the river terrace, 3 m at the centre block's back wall, 5-6 m at the
# back range's far corner), so back-side openings are set from the real ground there.
import gzip, json, struct
_TD = os.path.join(kit.ROOT, "data", "terrain")
_TI = json.load(open(os.path.join(_TD, "terrain.json")))
_TC = {}
NOTES = []


def ground(u, v):
    """Game ground height above Y0 at local (u, v)."""
    x = OX + AXg.x * u + AYg.x * v
    z = OZ + AXg.y * u + AYg.y * v
    i, j = math.floor(x / 1000), math.floor(z / 1000)
    if (i, j) not in _TC:
        b = gzip.decompress(open(os.path.join(_TD, "h_%d_%d.bin" % (i, j)), "rb").read())
        _TC[(i, j)] = struct.unpack("<%dh" % (len(b) // 2), b)
    h, res, n = _TC[(i, j)], _TI["res"], int(_TI["n"])
    fx, fz = (x - i * 1000) / res, (z - j * 1000) / res
    a, b = min(max(math.floor(fx), 0), n - 2), min(max(math.floor(fz), 0), n - 2)
    tx, tz = fx - a, fz - b
    k = b * n + a
    g = lambda q: h[q] * 0.1
    return (g(k) * (1 - tx) + g(k + 1) * tx) * (1 - tz) + (g(k + n) * (1 - tx) + g(k + n + 1) * tx) * tz - Y0


A, Bq, Cq, Dq, Eq, Fq, Gq = [L(p) for p in FOOT]
VF = (Fq.y + Gq.y) / 2          # front wall line (about -9.62)
VB = 1.25                       # back wall line of the centre block and wing A
UA = (Gq.x + A.x) / 2           # end of wing A (about 15.84)
UBq = Fq.x                      # end of wing B at the front (-15.88)
CW = 7.0                        # centre block half width

E3 = Vector((AXg.x, -AXg.y))     # Blender direction of +u
F3 = Vector((AYg.x, -AYg.y))     # Blender direction of +v


def P(u, v):
    q = E3 * u + F3 * v
    return (q.x, q.y)


ROT = math.atan2(E3.y, E3.x)


def B(key, u, v, z0, su, sv, sz):
    x, y = P(u, v)
    return box(key, x, y, z0, su, sv, sz, ROT)


def polyL(key, verts, faces, closed=True):
    ob = poly(key, [(*P(u, v), z) for u, v, z in verts], faces)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
    return ob


def grow(pts, d):
    """Offset a convex outline outwards by about d (each corner pushed out along its bisector)."""
    n = len(pts)
    out = []
    for i in range(n):
        p = Vector(pts[i])
        a = (p - Vector(pts[i - 1])).normalized()
        b = (Vector(pts[(i + 1) % n]) - p).normalized()
        na, nb = Vector((a.y, -a.x)), Vector((b.y, -b.x))
        c = Vector(pts[0]) * 0
        for q in pts:
            c += Vector(q) / n
        if na.dot(p - c) < 0:
            na, nb = -na, -nb
        m = (na + nb).normalized()
        out.append(tuple(p + m * d / max(m.dot(na), 0.3)))
    return out


def prismL(key, pts, z0, z1):
    return prism(key, [P(u, v) for u, v in pts], z0, z1)


def hipL(key, u0, u1, v0, v1, z, rise):
    """Hipped roof solid over the (already overhung) rectangle, eaves at z."""
    su, sv = u1 - u0, v1 - v0
    h = min(su, sv) / 2
    um, vm = (u0 + u1) / 2, (v0 + v1) / 2
    if su >= sv:
        r0, r1 = (u0 + h, vm), (u1 - h, vm)
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4), (3, 2, 1, 0)]
    else:
        r0, r1 = (um, v0 + h), (um, v1 - h)
        f = [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (3, 2, 1, 0)]
    if abs(su - sv) < 0.05:
        r1 = (r1[0] + 0.02, r1[1])
    v = [(u0, v0, z), (u1, v0, z), (u1, v1, z), (u0, v1, z), (*r0, z + rise), (*r1, z + rise)]
    return polyL(key, v, f)


class Face:
    """A wall face from local point a to b; `inside` is a point inside the building."""

    def __init__(s, a, b, inside):
        a, b = Vector(a), Vector(b)
        t = b - a
        s.L = t.length
        s.t = t / s.L
        s.m = (a + b) / 2
        n = Vector((-s.t.y, s.t.x))
        if n.dot(s.m - Vector(inside)) < 0:
            n = -n
        s.n = n

    def pt(s, sp, d):
        q = s.m + s.t * sp + s.n * d
        return (q.x, q.y)


def quad(key, fc, s0, s1, z0, z1, d):
    p0, p1 = fc.pt(s0, d), fc.pt(s1, d)
    v = [(*p0, z0), (*p1, z0), (*p1, z1), (*p0, z1)]
    w = [Vector((*P(a, b), z)) for a, b, z in v]
    n = (w[1] - w[0]).cross(w[3] - w[0])
    out = E3 * fc.n.x + F3 * fc.n.y
    if n.x * out.x + n.y * out.y < 0:
        v = list(reversed(v))
    return polyL(key, v, [(0, 1, 2, 3)], closed=False)


def fbox(key, fc, s, d, z0, w, depth, h):
    """Box against a wall face: w along it, `depth` out from it starting d proud."""
    u, v = fc.pt(s, d + depth / 2)
    x, y = P(u, v)
    tb = E3 * fc.t.x + F3 * fc.t.y
    return box(key, x, y, z0, w, depth, h, math.atan2(tb.y, tb.x))


def window(fc, s, z0, w, h, arch_=True, sill=True):
    quad(GLASS, fc, s - w / 2, s + w / 2, z0, z0 + h, 0.02)
    t = 0.09
    quad(WHITE, fc, s - w / 2, s - w / 2 + t, z0, z0 + h, 0.045)
    quad(WHITE, fc, s + w / 2 - t, s + w / 2, z0, z0 + h, 0.045)
    quad(WHITE, fc, s - w / 2, s + w / 2, z0 + h - t, z0 + h, 0.045)
    quad(WHITE, fc, s - w / 2, s + w / 2, z0, z0 + t, 0.045)
    b = 0.035
    for k in (-1, 1):
        quad(WHITE, fc, s + k * w / 6 - b / 2, s + k * w / 6 + b / 2, z0, z0 + h, 0.04)
    for fz in (0.25, 0.5, 0.75):
        zz = z0 + h * fz
        e = 0.03 if fz == 0.5 else 0.018
        quad(WHITE, fc, s - w / 2, s + w / 2, zz - e, zz + e, 0.04)
    if sill:
        fbox(STONE, fc, s, 0.0, z0 - 0.12, w + 0.24, 0.12, 0.12)
    if arch_:
        quad(RUBBED, fc, s - w / 2 - 0.12, s + w / 2 + 0.12, z0 + h, z0 + h + 0.3, 0.025)


def gnd_at(fc, s):
    """Highest ground just outside a wall face across a 1.6 m wide opening at s."""
    return max(ground(*fc.pt(s + k, 0.6)) for k in (-0.8, 0.0, 0.8))


def gwindow(fc, s, z0, w, h, **kw):
    """A window, left out where the sloping ground outside would bury its sill."""
    if gnd_at(fc, s) > z0 - 0.3:
        return
    window(fc, s, z0, w, h, **kw)


# heights above Y0 (real ground is 0.3 m above Y0)
EAVES, CORN, TOP = 8.0, 8.22, 11.7         # centre block: wall top, roof eaves, mapped roof top
W_EAVES, W_CORN, W_TOP = 5.8, 5.98, 8.5     # wings
X_TOP = 7.9                                 # back range wall top (built into the slope: ground up to 5.8)
OVER = 0.4
ROWS_C = [(1.55, 2.0), (4.75, 2.0)]
ROWS_W = [(1.55, 1.8), (4.0, 1.35)]


def build():
    reset()
    inside_c = (0, -4)
    # ---------------- walls ----------------
    B(BRICK, 0, (VF + VB) / 2, 0, 2 * CW, VB - VF, EAVES)                          # centre block
    wa = [(CW - 0.05, VF), (Gq.x, Gq.y), (A.x, A.y), (CW - 0.05, VB)]                  # wing A (u+)
    prismL(BRICK, wa, 0, W_EAVES)
    ub_back = Fq.x + (Eq.x - Fq.x) * (VB - Fq.y) / (Eq.y - Fq.y)                        # wing B end at v = VB
    wb = [(-CW + 0.05, VF), (-CW + 0.05, VB), (ub_back, VB), (Fq.x, Fq.y)]             # wing B (u-)
    prismL(BRICK, wb, 0, W_EAVES)
    xr = [(ub_back + 0.02, VB - 0.05), (Bq.x, VB - 0.05), (Cq.x, Cq.y), (Dq.x, Dq.y), (Eq.x, Eq.y)]
    prismL(BRICK, xr, 0, X_TOP)                                                     # back range (u-, +v)
    xin = [(ub_back + 0.3, VB + 0.2), (Bq.x - 0.3, VB + 0.2), (Cq.x - 0.3, Cq.y - 0.05),
           (Dq.x + 0.15, Dq.y - 0.3), (Eq.x + 0.25, Eq.y - 0.35)]
    prismL(LEAD, xin, X_TOP - 0.2, X_TOP + 0.03)                                    # flat roof inside
    for i in range(len(xr)):                                                        # brick parapet + coping
        a, b = xr[i], xr[(i + 1) % len(xr)]
        pa, pb = Vector((*P(*a), X_TOP + 0.15)), Vector((*P(*b), X_TOP + 0.15))
        beam(BRICK, pa, pb, 0.3, 0.3)
        beam(STONE, pa + Vector((0, 0, 0.19)), pb + Vector((0, 0, 0.19)), 0.4, 0.08)

    # plinth (stone) round the centre block and wings
    B(STONE, 0, (VF + VB) / 2, -0.3, 2 * CW + 0.1, VB - VF + 0.1, 1.2)
    B(STONE, (CW + UA) / 2, (VF + VB) / 2, -0.3, UA - CW + 0.05, VB - VF + 0.1, 0.9)
    prismL(STONE, grow(wb, 0.05), -0.3, 0.6)
    # stone string course between the storeys, cornices
    B(STONE, 0, (VF + VB) / 2, 4.2, 2 * CW + 0.12, VB - VF + 0.12, 0.25)
    B(WHITE, 0, (VF + VB) / 2, EAVES - 0.35, 2 * CW + 0.12, VB - VF + 0.12, 0.35)
    B(WHITE, 0, (VF + VB) / 2, EAVES, 2 * CW + 2 * OVER, VB - VF + 2 * OVER, CORN - EAVES)
    for su in (1, -1):
        uc = su * (CW + UA) / 2 if su > 0 else (-CW + UBq) / 2
        ln = (UA - CW) if su > 0 else (-CW - UBq)
        if su > 0:
            B(STONE, uc, (VF + VB) / 2, 3.55, ln + 0.1, VB - VF + 0.12, 0.2)
            B(WHITE, uc, (VF + VB) / 2, W_EAVES - 0.1, ln + 0.5, VB - VF + 0.5, W_CORN - W_EAVES + 0.1)
        else:
            prismL(STONE, grow(wb, 0.06), 3.55, 3.75)
            prismL(WHITE, grow(wb, 0.25), W_EAVES - 0.1, W_CORN)
    # brick corner pilasters on the centre block (redder rubbed brick)
    for su in (-1, 1):
        for vv in (VF, VB):
            sv = 1 if vv == VB else -1
            B(BRICK2, su * (CW - 0.35), vv + sv * 0.03, 0.9, 0.7, 0.06, EAVES - 1.25)

    # ---------------- roofs ----------------
    hipL(TILE, -CW - OVER, CW + OVER, VF - OVER, VB + OVER, CORN, TOP - CORN)
    hipL(TILE, CW - 0.3, UA + OVER, VF - OVER, VB + OVER, W_CORN, W_TOP - W_CORN)
    hipL(TILE, UBq - OVER, -CW + 0.3, VF - OVER, VB + OVER, W_CORN, W_TOP - W_CORN)
    k = (TOP - CORN) / ((VB - VF) / 2 + OVER)         # roof slope, rise per metre in

    # attic dormers on the front slope
    v_eave = VF - OVER
    for du in (-3.0, 0.0, 3.0):
        vd = VF + 0.55
        dz0, dz1 = CORN + 0.35, CORN + 1.6
        vb = v_eave + (dz1 - CORN) / k + 0.25
        B(TILE, du, (vd + vb) / 2, dz0 - 0.4, 1.3, vb - vd, dz1 - dz0 + 0.4)
        fd = Face((du - 1, vd), (du + 1, vd), (du, vd + 1))
        quad(WHITE, fd, -0.56, 0.56, dz0 - 0.1, dz1, 0.01)
        quad(GLASS, fd, -0.4, 0.4, dz0 + 0.05, dz1 - 0.12, 0.02)
        for a, b2, z0, z1 in ((-0.4, -0.33, dz0 + 0.05, dz1 - 0.12), (0.33, 0.4, dz0 + 0.05, dz1 - 0.12),
                              (-0.4, 0.4, (dz0 + dz1) / 2 - 0.03, (dz0 + dz1) / 2 + 0.03),
                              (-0.02, 0.02, dz0 + 0.05, dz1 - 0.12)):
            quad(WHITE, fd, a, b2, z0, z1, 0.04)
        hw, rz = 0.8, dz1 + 0.6
        r0 = vd - 0.15
        r1 = v_eave + (rz - CORN) / k + 0.1
        polyL(TILE, [(du - hw, r0, dz1 - 0.05), (du + hw, r0, dz1 - 0.05), (du, r0, rz),
                     (du - hw, r1, dz1 - 0.05), (du + hw, r1, dz1 - 0.05), (du, r1, rz)],
              [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])

    # chimney stacks: two on the centre block, one on each wing
    for u, v, z0, z1 in ((5.4, -4.2, EAVES - 1, 13.4), (-5.4, -4.2, EAVES - 1, 13.4),
                         (UA - 2.2, (VF + VB) / 2, W_EAVES - 1, 9.6), (UBq + 2.2, (VF + VB) / 2, W_EAVES - 1, 9.6)):
        B(BRICK, u, v, z0, 1.0, 2.0, z1 - z0)
        B(BRICK2, u, v, z1 - 0.5, 1.2, 2.2, 0.18)
        B(BRICK, u, v, z1, 1.15, 2.15, 0.2)
        for j in (-0.55, 0.0, 0.55):
            x, y = P(u, v + j)
            cyl(POT, x, y, z1 + 0.2, 0.65, 0.15, 8, r_top=0.11)

    # ---------------- windows ----------------
    f_front = Face((-CW, VF), (CW, VF), inside_c)
    f_back = Face((-CW + 0.6, VB), (CW, VB), inside_c)
    bays = [(i - 2) * 2.6 for i in range(5)]
    for i, s in enumerate(bays):
        for r, (z0, hh) in enumerate(ROWS_C):
            if i == 2 and r == 0:
                continue
            window(f_front, s, z0, 1.2, hh)
        if i != 2:
            quad(GLASS, f_front, s - 0.5, s + 0.5, 0.9, 1.25, 0.08)
    for s in bays:
        for z0, hh in ROWS_C:
            gwindow(f_back, s + 0.3, z0, 1.2, hh)
    # centre block ends, first floor above the wing roofs: a small attic-level light
    for su in (-1, 1):
        fe = Face((su * CW, VF), (su * CW, VB), inside_c)
        window(fe, 0.0, 6.55, 0.9, 1.1, arch_=False)

    wing_a_front = Face((CW, VF), (Gq.x, Gq.y), (11, -4))
    wing_a_back = Face((CW, VB), (A.x, A.y), (11, -4))
    wing_a_end = Face((Gq.x, Gq.y), (A.x, A.y), (11, -4))
    wing_b_front = Face((Fq.x, Fq.y), (-CW, VF), (-11, -4))
    wing_b_end = Face((Fq.x, Fq.y), (ub_back, VB), (-11, -4))
    for fc in (wing_a_front, wing_b_front, wing_a_back):
        for s in (-1.75, 1.75):
            for z0, hh in ROWS_W:
                gwindow(fc, s, z0, 1.2, hh)
    for fc in (wing_a_end, wing_b_end):
        for s in (-2.6, 2.6):
            for z0, hh in ROWS_W:
                gwindow(fc, s, z0, 1.2, hh)
    # back range (on the rising ground behind): windows and a door set from the ground outside
    x_side = Face((Cq.x, Cq.y), (Dq.x, Dq.y), (-11, 4))
    x_end = Face((ub_back, VB), (Eq.x, Eq.y), (-11, 4))
    for fc, spots in ((x_side, (-2.6, 2.6)), (x_end, (-3.4, 0.0, 3.4))):
        for s in spots:
            g = gnd_at(fc, s)
            z0 = max(1.45, g + 0.75)
            NOTES.append("back range window s=%.1f ground %.2f" % (s, g))
            if z0 + 1.25 + 0.3 < X_TOP - 0.05:
                window(fc, s, z0, 1.1, 1.25)
            if z0 + 2.3 + 1.25 + 0.3 < X_TOP - 0.05:  # low ground: a first-floor window above as well
                window(fc, s, z0 + 2.3, 1.1, 1.25)
    gd = ground(*x_side.pt(0.0, 0.3))
    quad(DOOR, x_side, -0.5, 0.5, gd - 0.1, gd + 2.15, 0.03)
    quad(WHITE, x_side, -0.6, 0.6, gd + 2.15, gd + 2.3, 0.04)

    # ---------------- entrance ----------------
    FL = 1.15                                       # raised ground floor level at the door
    quad(DOOR, f_front, -0.62, 0.62, FL, 3.45, 0.03)
    quad(GLASS, f_front, -0.58, 0.58, 3.55, 4.0, 0.03)
    quad(WHITE, f_front, -0.62, 0.62, 3.45, 3.55, 0.05)
    for su in (-1, 1):
        fbox(WHITE, f_front, su * 0.95, 0.0, FL, 0.32, 0.22, 3.0)         # pilasters
    fbox(WHITE, f_front, 0, 0.0, FL + 3.0, 2.4, 0.32, 0.28)                # entablature
    p0, p1 = f_front.pt(-1.3, 0.02), f_front.pt(1.3, 0.02)
    q0, q1 = f_front.pt(-1.3, 0.36), f_front.pt(1.3, 0.36)
    zt = FL + 3.28
    m0, m1 = f_front.pt(0, 0.02), f_front.pt(0, 0.36)
    polyL(WHITE, [(*p0, zt), (*p1, zt), (*m0, zt + 0.65), (*q0, zt), (*q1, zt), (*m1, zt + 0.65)],
          [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
    # steps from the terrace up to the door, with iron hand rails
    TER = 0.8                                       # terrace top: 0.1-0.4 m above the LIDAR ground under it
    nst = 3
    rise = (FL - TER) / nst
    for i in range(nst):
        dep = 0.32 * (nst - i)
        fbox(STONE, f_front, 0, 0.0, TER - 0.05, 2.6 - 0.0 * i, dep + 0.05, rise * (i + 1) + 0.05)
    run = 0.32 * nst
    for su in (-1, 1):
        a = f_front.pt(su * 1.2, run + 0.05)
        b = f_front.pt(su * 1.2, 0.05)
        pa = (*P(*a), TER + 0.9)
        pb = (*P(*b), FL + 0.9)
        beam(IRON, pa, pb, 0.03, verts=6)
        for pt_, z in ((a, TER), (b, FL)):
            x, y = P(*pt_)
            beam(IRON, (x, y, z), (x, y, z + 0.92), 0.025, verts=6)

    # ---------------- river terrace ----------------
    VT = VF - 4.0
    B(PAVE, 0, (VF + VT) / 2, -0.5, UA - UBq, VF - VT + 0.02, 0.5 + TER)
    f_ter = Face((UBq, VT), (UA, VT), (0, VF))
    for s0, s1 in ((UBq + 0.15, -1.6), (1.6, UA - 0.15)):
        um = (s0 + s1) / 2
        B(BRICK, um, VT + 0.18, TER, s1 - s0, 0.36, 0.75)
        B(STONE, um, VT + 0.18, TER + 0.75, s1 - s0 + 0.08, 0.46, 0.12)
    for su in (-1, 1):
        B(BRICK, su * 1.9, VT + 0.18, TER, 0.55, 0.55, 1.1)        # gate piers
        B(STONE, su * 1.9, VT + 0.18, TER + 1.1, 0.65, 0.65, 0.12)
    # terrace side walls back to the building
    for u in (UBq + 0.15, UA - 0.15):
        B(BRICK, u, (VF + VT) / 2, TER, 0.36, VF - VT, 0.75)
        B(STONE, u, (VF + VT) / 2, TER + 0.75, 0.46, VF - VT, 0.12)
    # pub tables on the terrace
    for u in (-11.5, -8.5, 8.5, 11.5):
        vt = VF - 2.0
        B("#4a3a2a", u, vt, TER + 0.72, 1.6, 0.75, 0.05)
        B("#4a3a2a", u, vt - 0.65, TER + 0.42, 1.6, 0.3, 0.04)
        B("#4a3a2a", u, vt + 0.65, TER + 0.42, 1.6, 0.3, 0.04)
        for su in (-0.6, 0.6):
            B("#4a3a2a", u + su, vt, TER, 0.08, 1.5, 0.72)

    # hanging pub sign on a bracket at the corner of wing A
    sa = f_front.pt(CW - 0.0, 0.0)
    x0, y0 = P(*wing_a_front.pt(-wing_a_front.L / 2 + 0.6, 0.0))
    x1, y1 = P(*wing_a_front.pt(-wing_a_front.L / 2 + 0.6, 1.3))
    beam(IRON, (x0, y0, 4.0), (x1, y1, 4.0), 0.04, verts=6)
    beam(IRON, (x0, y0, 3.4), (x1, y1, 4.0), 0.025, verts=6)
    xs, ys = P(*wing_a_front.pt(-wing_a_front.L / 2 + 0.6, 0.85))
    tb = E3 * wing_a_front.n.x + F3 * wing_a_front.n.y
    box("#1f3a2c", xs, ys, 2.85, 0.95, 0.08, 1.1, math.atan2(tb.y, tb.x))
    box("#c9a54a", xs, ys, 2.8, 1.05, 0.06, 1.2, math.atan2(tb.y, tb.x))

    cam = (-F3.x + 0.7 * E3.x, -F3.y + 0.7 * E3.y, 0.5)
    if os.environ.get("CH_BACK"):
        cam = (F3.x - 0.7 * E3.x, F3.y - 0.7 * E3.y, 0.6)
    return finish("command_house", cam=cam, lens=50)


try:
    info = build()
    with open(LOG, "w") as f:
        f.write("%s\nA=%s B=%s C=%s D=%s E=%s F=%s G=%s\n%s\nDONE\n" % (info, A, Bq, Cq, Dq, Eq, Fq, Gq, "\n".join(NOTES)))
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
