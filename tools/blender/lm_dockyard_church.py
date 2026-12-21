# Royal Dockyard Church, Historic Dockyard Chatham (1808, Edward Holl): a plain preaching box of yellow
# stock brick on a stone plinth, two tiers of round-arched windows (short below the galleries, tall
# above), a stone band at gallery level and a stone cornice; a shallow slate roof with full pediments on
# both ends (brick tympanum with an oculus) and a small white bell cupola with a lead dome on the ridge
# over the entrance end. The entrance (south) end has a central doorway with stone surround and steps
# and two side doors.
# Built on the mapped OpenStreetMap footprint (data/tiles/t_-1_-1.json): ground 12.6 m, eaves 12.4 m,
# roof 16.4 m above ground. Look from the owner's Gemini render (docs/gemini/landmarks/dockyard_church.png).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_dockyard_church.py
# (log: tools/blender/dockyard_church.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, beam, finish, reset

LOG = os.path.join(kit.HERE, "dockyard_church.log")

OX, OZ, Y0 = -216.6, -282.6, 12.2
# mapped footprint (game x, z): A-B is the north (back) end, C-D-E the south (entrance) end;
# D lies 0.5 m off the C-E line, so the model is the rectangle A, B, C, E
FOOT = [(-222.2, -300.2), (-201.0, -292.0), (-210.5, -265.1), (-221.9, -268.7), (-232.6, -273.1)]

BRICK, STONE, WHITE = "ch_stock_g", "ch_ashlar_lt", "#efede6"
SLATE, LEAD, GLASS, DOOR = "ch_slate", "#6b7178", "#1b2228", "#5a3a26"
ARCHB, GOLD, DARK = "#9a8058", "#c9a23a", "#2a2c2e"

EAVES = 12.8            # top of brick wall above Y0 (mapped 12.4 m + 0.4 m sunk)
CORN = 13.0             # top of the stone cornice
RIDGE = 16.8            # mapped roof top (16.4 m + 0.4 m)
OVER = 0.45             # roof overhang beyond the side walls
XOVER = 0.4             # roof overhang beyond the pediment faces


def G(p):
    return Vector((p[0] - OX, -(p[1] - OZ)))


A, Bp, C, D, Ee = [G(p) for p in FOOT]
CEN = (A + Bp + C + Ee) / 4
E = ((C - Bp) + (Ee - A)).normalized()           # along the long axis, towards the entrance end
LEN = ((C - Bp).length + (Ee - A).length) / 2
WID = ((Bp - A).length + (C - Ee).length) / 2
F = Vector((-E.y, E.x))
ROT = math.atan2(E.y, E.x)
HL, HW = LEN / 2, WID / 2
K = (RIDGE - CORN) / (HW + OVER)                  # roof slope


def P(u, v):
    q = CEN + E * u + F * v
    return (q.x, q.y)


def P3(u, v, z):
    return (*P(u, v), z)


def B(key, u, v, z0, su, sv, sz):
    x, y = P(u, v)
    return box(key, x, y, z0, su, sv, sz, ROT)


def polyL(key, verts, faces, closed=True):
    ob = poly(key, [P3(u, v, z) for u, v, z in verts], faces)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
    return ob


# wall faces: centre (u, v), tangent (u, v), outward normal (u, v)
FACES = {
    "front": ((HL, 0), (0, 1), (1, 0)),     # south, entrance end
    "back": ((-HL, 0), (0, -1), (-1, 0)),   # north end
    "east": ((0, -HW), (1, 0), (0, -1)),
    "west": ((0, HW), (-1, 0), (0, 1)),
}


def fpt(face, s, d):
    (cu, cv), (tu, tv), (nu, nv) = FACES[face]
    return (cu + tu * s + nu * d, cv + tv * s + nv * d)


def fpoly(key, face, pts, faces, d):
    """Flat mesh on a wall face from (s, z) points, d metres proud, facing outward."""
    v = [(*fpt(face, s, d), z) for s, z in pts]
    w = [Vector(P3(*q)) for q in v]
    f0 = faces[0]
    n = (w[f0[1]] - w[f0[0]]).cross(w[f0[2]] - w[f0[0]])
    nu, nv = FACES[face][2]
    out = E * nu + F * nv
    if n.x * out.x + n.y * out.y < 0:
        faces = [tuple(reversed(f)) for f in faces]
    return polyL(key, v, faces, closed=False)


def quad(key, face, s0, s1, z0, z1, d):
    return fpoly(key, face, [(s0, z0), (s1, z0), (s1, z1), (s0, z1)], [(0, 1, 2, 3)], d)


def fbox(key, face, s, d, z0, w, depth, h):
    u, v = fpt(face, s, d + depth / 2)
    if face in ("front", "back"):
        return B(key, u, v, z0, depth, w, h)
    return B(key, u, v, z0, w, depth, h)


def disc(key, face, s, zc, r, d, segs=10, a0=0.0, a1=math.pi):
    """Fan (half disc by default) on a wall face."""
    pts = [(s, zc)] + [(s + r * math.cos(a0 + (a1 - a0) * i / segs), zc + r * math.sin(a0 + (a1 - a0) * i / segs))
                       for i in range(segs + 1)]
    return fpoly(key, face, pts, [(0, i, i + 1) for i in range(1, segs + 1)], d)


def ring(key, face, s, zc, r0, r1, d, segs=10, a0=0.0, a1=math.pi):
    pts, fs = [], []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * i / segs
        pts += [(s + r0 * math.cos(a), zc + r0 * math.sin(a)), (s + r1 * math.cos(a), zc + r1 * math.sin(a))]
    for i in range(segs):
        b = i * 2
        fs.append((b, b + 1, b + 3, b + 2))
    return fpoly(key, face, pts, fs, d)


def arched(face, s, z0, w, h, bars=True):
    """Round-headed sash window: total height h (springing at h - w/2), white frame and glazing bars,
    stone sill, brick arch over the head."""
    r = w / 2
    zs = z0 + h - r
    t = 0.08
    quad(GLASS, face, s - r, s + r, z0, zs, 0.02)
    disc(GLASS, face, s, zs, r, 0.02, 8)
    quad(WHITE, face, s - r, s - r + t, z0, zs, 0.045)
    quad(WHITE, face, s + r - t, s + r, z0, zs, 0.045)
    quad(WHITE, face, s - r, s + r, z0, z0 + t, 0.045)
    ring(WHITE, face, s, zs, r - t, r, 0.045, 8)
    if bars:
        b = 0.03
        quad(WHITE, face, s - b, s + b, z0, zs + r - t, 0.04)
        n = max(2, int((zs - z0) / 0.75))
        for i in range(1, n + 1):
            zz = z0 + (zs - z0) * i / (n + 0.0001) if i < n else zs
            quad(WHITE, face, s - r, s + r, zz - b, zz + b, 0.04)
    fbox(STONE, face, s, 0.0, z0 - 0.14, w + 0.3, 0.14, 0.14)
    ring(ARCHB, face, s, zs, r, r + 0.3, 0.02, 8)


# window rows: (bottom, total height, width)
LOW = (2.0, 2.4, 1.2)
UP = (6.7, 4.6, 1.5)
BAND = 5.4
SBAY = LEN / 7.3
EBAY = WID / 5.4


def build():
    reset()
    # walls, plinth, gallery band, cornice
    B(BRICK, 0, 0, 0, LEN, WID, EAVES)
    B(STONE, 0, 0, -0.3, LEN + 0.14, WID + 0.14, 1.1)
    B(STONE, 0, 0, BAND, LEN + 0.12, WID + 0.12, 0.3)
    B(STONE, 0, 0, EAVES - 0.55, LEN + 0.12, WID + 0.12, 0.35)      # frieze
    B(STONE, 0, 0, EAVES - 0.2, LEN + 0.5, WID + 0.5, CORN - EAVES + 0.2)   # projecting cornice
    # brick corner pilasters
    for su in (-1, 1):
        for sv in (-1, 1):
            B(BRICK, su * (HL - 0.4), sv * (HW + 0.03), 0.8, 0.8, 0.06, EAVES - 1.35)
            B(BRICK, su * (HL + 0.03), sv * (HW - 0.4), 0.8, 0.06, 0.8, EAVES - 1.35)

    # roof: shallow gable, ridge along the long axis, closed solid
    ou, ov = HL + XOVER, HW + OVER
    th = 0.18
    rv = [(-ou, -ov, CORN), (ou, -ov, CORN), (ou, 0, RIDGE), (-ou, 0, RIDGE), (-ou, ov, CORN), (ou, ov, CORN),
          (-ou, -ov, CORN - th), (ou, -ov, CORN - th), (ou, 0, RIDGE - th), (-ou, 0, RIDGE - th), (-ou, ov, CORN - th), (ou, ov, CORN - th)]
    polyL(SLATE, rv, [(0, 1, 2, 3), (3, 2, 5, 4), (6, 9, 8, 7), (9, 10, 11, 8), (0, 6, 7, 1), (4, 5, 11, 10),
                      (0, 3, 9, 6), (3, 4, 10, 9), (1, 7, 8, 2), (2, 8, 11, 5)])
    # lead ridge roll
    a, b = P3(-ou, 0, RIDGE + 0.02), P3(ou, 0, RIDGE + 0.02)
    beam(LEAD, a, b, 0.12, verts=6)

    # pediments on both ends: brick tympanum, stone raking cornices, oculus
    for su in (-1, 1):
        face = "front" if su == 1 else "back"
        u0 = su * HL
        zt = RIDGE - 0.25
        polyL(BRICK, [(u0 - su * 0.4, -HW, CORN), (u0 - su * 0.4, HW, CORN), (u0 - su * 0.4, 0, zt),
                      (u0, -HW, CORN), (u0, HW, CORN), (u0, 0, zt)],
              [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
        for sv in (-1, 1):
            a = P3(su * (HL + 0.12), sv * (HW + 0.3), CORN - 0.05)
            b = P3(su * (HL + 0.12), 0, RIDGE - 0.05)
            beam(STONE, a, b, 0.5, 0.3)
        zc = CORN + 1.55
        disc(GLASS, face, 0, zc, 0.7, 0.02, 14, 0, 2 * math.pi)
        ring(STONE, face, 0, zc, 0.7, 0.95, 0.04, 14, 0, 2 * math.pi)
        for ang in (0, math.pi / 2):
            ca, sa = math.cos(ang) * 0.7, math.sin(ang) * 0.7
            fpoly(WHITE, face, [(-ca - sa * 0.04, zc - sa + ca * 0.04), (ca - sa * 0.04, zc + sa + ca * 0.04),
                                (ca + sa * 0.04, zc + sa - ca * 0.04), (-ca + sa * 0.04, zc - sa - ca * 0.04)],
                  [(0, 1, 2, 3)], 0.035)

    # long sides: seven bays, two tiers
    for face in ("east", "west"):
        for i in range(7):
            s = (i - 3) * SBAY
            arched(face, s, LOW[0], LOW[2], LOW[1])
            arched(face, s, UP[0], UP[2], UP[1])

    # ends: five bays; entrance end has the main door and two side doors
    for face in ("front", "back"):
        for i in range(5):
            s = (i - 2) * EBAY
            arched(face, s, UP[0], UP[2], UP[1])
            if face == "front" and i in (0, 2, 4):
                continue
            if face == "back" and i == 2:
                continue
            arched(face, s, LOW[0], LOW[2], LOW[1])

    # main doorway (front centre): stone surround, frieze and cornice, double doors, fanlight, round steps
    fl = 0.8
    quad(DOOR, "front", -0.85, 0.85, fl, fl + 3.1, 0.03)
    quad(DARK, "front", -0.03, 0.03, fl, fl + 3.1, 0.045)
    quad(GLASS, "front", -0.85, 0.85, fl + 3.2, fl + 3.8, 0.03)
    for sv in (-1, 1):
        fbox(STONE, "front", sv * 1.15, 0.0, fl, 0.5, 0.22, 3.9)
    fbox(STONE, "front", 0, 0.0, fl + 3.1, 1.8, 0.16, 0.1)
    fbox(STONE, "front", 0, 0.0, fl + 3.9, 2.9, 0.26, 0.45)
    fbox(STONE, "front", 0, 0.0, fl + 4.35, 3.3, 0.45, 0.18)
    x, y = P(HL, 0)
    cyl(STONE, x, y, -0.3, 0.75, 2.4, 16)
    cyl(STONE, x, y, -0.3, 1.1, 1.8, 16)
    # side doors (front) and the back door: stone architrave, cornice hood, panelled door, steps
    doors = [("front", -2 * EBAY), ("front", 2 * EBAY), ("back", 0.0)]
    for face, s in doors:
        quad(DOOR, face, s - 0.6, s + 0.6, fl, fl + 2.7, 0.03)
        quad(DARK, face, s - 0.02, s + 0.02, fl, fl + 2.7, 0.045)
        for sv in (-1, 1):
            fbox(STONE, face, s + sv * 0.75, 0.0, fl, 0.3, 0.16, 2.95)
        fbox(STONE, face, s, 0.0, fl + 2.7, 1.8, 0.16, 0.25)
        fbox(STONE, face, s, 0.0, fl + 2.95, 2.1, 0.38, 0.18)
        fbox(STONE, face, s, 0.0, -0.3, 2.0, 0.9, 1.1)
        fbox(STONE, face, s, 0.9, -0.3, 2.0, 0.4, 0.8)

    # bell cupola on the ridge over the entrance end: white square base, open octagonal stage on eight
    # columns, entablature, lead dome, gilt ball and weathervane
    cu = HL - 3.0
    cx, cy = P(cu, 0)
    B(WHITE, cu, 0, RIDGE - 0.9, 2.6, 2.6, 2.1)
    B(LEAD, cu, 0, RIDGE + 1.2, 2.85, 2.85, 0.15)
    z1 = RIDGE + 1.35
    cyl(WHITE, cx, cy, z1, 0.22, 1.15, 8)
    cyl(DARK, cx, cy, z1 + 0.2, 1.65, 0.6, 8)
    for i in range(8):
        a = (i + 0.5) * math.pi / 4
        px, py = cx + math.cos(a) * 0.95, cy + math.sin(a) * 0.95
        beam(WHITE, (px, py, z1 + 0.2), (px, py, z1 + 1.85), 0.07, verts=6)
    cyl(WHITE, cx, cy, z1 + 1.85, 0.32, 1.18, 8)
    cyl(LEAD, cx, cy, z1 + 2.17, 0.35, 1.05, 12, 0.9)
    cyl(LEAD, cx, cy, z1 + 2.52, 0.35, 0.9, 12, 0.62)
    cyl(LEAD, cx, cy, z1 + 2.87, 0.3, 0.62, 12, 0.15)
    cyl(GOLD, cx, cy, z1 + 3.15, 0.25, 0.14, 8, 0.14)
    zt = z1 + 3.4
    beam(DARK, (cx, cy, zt), (cx, cy, zt + 1.5), 0.025, verts=4)
    eu = (E.x, E.y)
    fv = (F.x, F.y)
    beam(DARK, (cx - fv[0] * 0.35, cy - fv[1] * 0.35, zt + 0.9), (cx + fv[0] * 0.35, cy + fv[1] * 0.35, zt + 0.9), 0.025, verts=4)
    beam(DARK, (cx - eu[0] * 0.35, cy - eu[1] * 0.35, zt + 0.9), (cx + eu[0] * 0.35, cy + eu[1] * 0.35, zt + 0.9), 0.025, verts=4)
    beam(GOLD, (cx - eu[0] * 0.5, cy - eu[1] * 0.5, zt + 1.3), (cx + eu[0] * 0.5, cy + eu[1] * 0.5, zt + 1.3), 0.04, 0.12)

    cam = os.environ.get("DC_CAM")
    if cam:
        c = [float(t) for t in cam.split(",")]
    else:
        c = (E.x + 0.8 * F.x, E.y + 0.8 * F.y, 0.45)
    return finish("dockyard_church", cam=c, lens=50)


try:
    info = build()
    with open(LOG, "w") as f:
        f.write("%s\nE=(%.4f,%.4f) F=(%.4f,%.4f) LEN=%.2f WID=%.2f CEN=(%.3f,%.3f)\nDONE\n"
                % (info, E.x, E.y, F.x, F.y, LEN, WID, CEN.x, CEN.y))
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
