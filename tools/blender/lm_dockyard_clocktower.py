# Clocktower Building, Historic Dockyard Chatham (1723): the oldest surviving naval storehouse in the yard.
# Long, narrow three-storey brick range (Grade II*): the timber upper storeys were encased in brick in 1802 and
# the ground floor, first open to the saw pits, was bricked in about 1830. As it stands (Geograph photos 8037607
# and 2516039): plain red-brown brick with a darker, greyer ground storey, a 16-window range of six-over-six
# sashes with segmental brick heads on every floor, three windows a floor on the ends, a plain eaves and a hipped
# slate roof. No arcade, no stone bands, no chimneys. On the middle of the ridge stands the white 1802 clock
# tower: a low base stage with mullion windows, a sloped copper-coloured weathering, a square clock stage with a
# black and gilt dial on each face, and above it four curved brackets carrying a small swept cap over the open
# bell, with a gilt ball and weathervane.
# Built on the mapped OpenStreetMap footprint (data/tiles/t_-1_-1.json, "Clocktower building"): ground 4.6 m,
# wall 9.0 m, roof 11.2 m above ground.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_dockyard_clocktower.py
# (log: tools/blender/dockyard_clocktower.log; set env CT_CAM="x,y,z" to render another view)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "dockyard_clocktower.log")
# preview copy of the game's ch_brick_brown (scripts/lm_chatham.gd TEX), which kit.GAME_TEX does not list
kit.GAME_TEX.setdefault("ch_brick_brown", ("Bricks097", 0.6, "#5e4034"))

OX, OZ, Y0 = -170.95, -515.45, 4.2
# mapped footprint (game x, z); A-B and C-D are the short ends, D-A the west (river side) front
FOOT = [(-159.7, -541.7), (-151.5, -536.4), (-182.2, -489.2), (-190.4, -494.5)]

BRICK, BRICK_LOW, RUBBED, STONE = "ch_brick_old", "ch_brick_brown", "#9a4c38", "ch_ashlar_lt"
WHITE, SLATE, LEAD, GLASS = "#efede6", "ch_slate", "#5b6066", "#1b2228"
DOOR, DIAL, GOLD, DARK, COPPER = "#2f6b70", "#17191d", "#c9a23a", "#202326", "#b5845a"

GROUND = 0.4            # real ground above Y0 (the walls start 0.4 m below it so they never float)
FLOOR1 = 3.4            # top of the darker ground storey
EAVES = 9.4             # top of the brick wall (mapped 9.0 m + 0.4)
CORN = 9.62             # top of the eaves board / roof eaves line
RIDGE = 11.6            # mapped roof top (11.2 m + 0.4)
OVER = 0.35             # roof overhang
NB = 16                 # windows on the long fronts (listing: 16-window range)

CAM = tuple(float(c) for c in os.environ.get("CT_CAM", "0,0,0").split(",")) if os.environ.get("CT_CAM") else None


def G(p):
    return Vector((p[0] - OX, -(p[1] - OZ)))


A, Bp, C, D = [G(p) for p in FOOT]
CEN = (A + Bp + C + D) / 4
E = ((C - Bp) + (D - A)).normalized()            # along the range
LEN = ((C - Bp).length + (D - A).length) / 2
WID = ((Bp - A).length + (C - D).length) / 2
F = Vector((-E.y, E.x))
if F.dot(((A + D) / 2) - CEN) < 0:                # F points out of the west (D-A) front
    F = -F
ROT = math.atan2(E.y, E.x)
HL, HW = LEN / 2, WID / 2
BAY = LEN / NB


def P(u, v):
    q = CEN + E * u + F * v
    return (q.x, q.y)


def W3(u, v, z):
    return Vector((*P(u, v), z))


def B(key, u, v, z0, su, sv, sz):
    """Box centred at local (u, v), su along the range, sv across it."""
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


def frustum(key, z0, z1, a, b):
    """Square frustum centred on the range: half width a at z0, b at z1 (closed)."""
    v = [(-a, -a, z0), (a, -a, z0), (a, a, z0), (-a, a, z0), (-b, -b, z1), (b, -b, z1), (b, b, z1), (-b, b, z1)]
    return polyL(key, v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


# wall faces: (centre (u, v), tangent (u, v), outward normal (u, v))
def face_spec(cu, cv, tu, tv, nu, nv):
    return ((cu, cv), (tu, tv), (nu, nv))


FACES = {
    "west": face_spec(0, HW, 1, 0, 0, 1),
    "east": face_spec(0, -HW, -1, 0, 0, -1),
    "n": face_spec(HL, 0, 0, -1, 1, 0),
    "s": face_spec(-HL, 0, 0, 1, -1, 0),
}


def fpt(spec, s, d):
    (cu, cv), (tu, tv), (nu, nv) = spec
    return (cu + tu * s + nu * d, cv + tv * s + nv * d)


def plate(key, spec, pts, d):
    """A flat polygon on a face: pts are (along, height) points, d metres proud, turned to face outward."""
    if isinstance(spec, str):
        spec = FACES[spec]
    v = [(*fpt(spec, s, d), z) for s, z in pts]
    w = [W3(*p) for p in v]
    n = Vector((0, 0, 0))
    for i in range(len(w)):
        a, b = w[i], w[(i + 1) % len(w)]
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    nu, nv = spec[2]
    out = E * nu + F * nv
    if n.x * out.x + n.y * out.y < 0:
        v = list(reversed(v))
    return polyL(key, v, [tuple(range(len(v)))], closed=False)


def rect(key, spec, s0, s1, z0, z1, d):
    return plate(key, spec, [(s0, z0), (s1, z0), (s1, z1), (s0, z1)], d)


def fbox(key, face, s, d, z0, w, depth, h):
    """Box against a wall face: w along the face, `depth` out from it starting d proud."""
    u, v = fpt(FACES[face], s, d + depth / 2)
    if face in ("west", "east"):
        return B(key, u, v, z0, w, depth, h)
    return B(key, u, v, z0, depth, w, h)


def seg_head(face, s, z, w):
    """Segmental brick arch over an opening of width w whose top is at z."""
    hw = w / 2 + 0.1
    top = [(s + hw * x, z + 0.22 + 0.1 * (1 - x * x)) for x in (1, 0.5, 0, -0.5, -1)]
    plate(RUBBED, face, [(s - hw, z), (s + hw, z)] + top, 0.025)


def sash(face, s, z0, w, h):
    rect(GLASS, face, s - w / 2, s + w / 2, z0, z0 + h, 0.02)
    t = 0.09
    rect(WHITE, face, s - w / 2, s - w / 2 + t, z0, z0 + h, 0.045)
    rect(WHITE, face, s + w / 2 - t, s + w / 2, z0, z0 + h, 0.045)
    rect(WHITE, face, s - w / 2, s + w / 2, z0 + h - t, z0 + h, 0.045)
    rect(WHITE, face, s - w / 2, s + w / 2, z0, z0 + t, 0.045)
    b = 0.035
    for k in (-1, 1):
        rect(WHITE, face, s + k * w / 6 - b / 2, s + k * w / 6 + b / 2, z0, z0 + h, 0.04)
    for fz, bb in ((0.5, 0.03), (0.25, 0.018), (0.75, 0.018)):
        zz = z0 + h * fz
        rect(WHITE, face, s - w / 2, s + w / 2, zz - bb, zz + bb, 0.04)
    fbox(STONE, face, s, 0.0, z0 - 0.12, w + 0.22, 0.1, 0.12)               # stone sill
    seg_head(face, s, z0 + h, w)


def door(face, s, w=1.05, h=2.35):
    z0 = GROUND
    rect(WHITE, face, s - w / 2 - 0.1, s + w / 2 + 0.1, z0, z0 + h + 0.1, 0.03)
    rect(DOOR, face, s - w / 2, s + w / 2, z0, z0 + h - 0.45, 0.045)
    rect(GLASS, face, s - w / 2, s + w / 2, z0 + h - 0.38, z0 + h, 0.045)  # fanlight
    seg_head(face, s, z0 + h + 0.1, w + 0.2)
    fbox(STONE, face, s, 0.0, GROUND - 0.25, w + 0.5, 0.4, 0.27)           # stone step


# window rows: (bottom, height); the ground-storey windows are a little smaller
ROWS = [(1.15, 1.45), (4.05, 1.75), (7.0, 1.65)]


def build():
    reset()
    # brick walls; the ground storey is the darker, greyer brick of the c.1830 infill
    B(BRICK, 0, 0, 0, LEN, WID, EAVES)
    B(BRICK_LOW, 0, 0, 0, LEN + 0.016, WID + 0.016, FLOOR1)
    # plain eaves: pale fascia and soffit board
    B(WHITE, 0, 0, EAVES - 0.02, LEN + 2 * OVER + 0.06, WID + 2 * OVER + 0.06, CORN - EAVES + 0.02)

    # hipped slate roof (closed solid) up to the mapped roof height, lead ridge and hip rolls
    ou, ov = HL + OVER, HW + OVER
    h = ov
    zl = CORN
    rv = [(-ou, -ov, zl), (ou, -ov, zl), (ou, ov, zl), (-ou, ov, zl), (-ou + h, 0, RIDGE), (ou - h, 0, RIDGE)]
    polyL(SLATE, rv, [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4), (3, 2, 1, 0)])
    beam(LEAD, W3(-ou + h, 0, RIDGE), W3(ou - h, 0, RIDGE), 0.08, verts=6)
    for su in (-1, 1):
        for sv in (-1, 1):
            beam(LEAD, W3(su * ou, sv * ov, zl + 0.03), W3(su * (ou - h), 0, RIDGE), 0.06, verts=4)

    # long fronts: 16 windows a floor, a door in place of a ground-floor window here and there
    doors = {"west": (4, 11), "east": (8,)}
    for face in ("west", "east"):
        for i in range(NB):
            s = (i - (NB - 1) / 2) * BAY
            for r, (z0, hh) in enumerate(ROWS):
                if r == 0 and i in doors[face]:
                    door(face, s)
                else:
                    sash(face, s, z0, 1.1, hh)
    # ends: three windows a floor; a door at the south end
    for face in ("n", "s"):
        for sv in (-1, 0, 1):
            s = sv * HW * 0.62
            for r, (z0, hh) in enumerate(ROWS):
                if r == 0 and face == "s" and sv == 0:
                    door(face, s)
                else:
                    sash(face, s, z0, 1.1, hh)

    # ---- the 1802 clock tower on the middle of the ridge
    TB = 1.65                                  # half width of the base stage
    T = 1.4                                    # half width of the clock stage
    B(LEAD, 0, 0, RIDGE - 1.2, 2 * TB + 0.2, 2 * TB + 0.2, 1.3)          # lead flashing where it meets the slates
    B(WHITE, 0, 0, RIDGE + 0.1, 2 * TB, 2 * TB, 1.0)                    # base stage
    tb_faces = [face_spec(0, TB, 1, 0, 0, 1), face_spec(0, -TB, -1, 0, 0, -1),
                face_spec(TB, 0, 0, -1, 1, 0), face_spec(-TB, 0, 0, 1, -1, 0)]
    for spec in tb_faces:                                                 # mullion windows in the base stage
        rect(GLASS, spec, -0.85, 0.85, RIDGE + 0.42, RIDGE + 0.95, 0.02)
        for m in (-0.85, -0.28, 0.28, 0.85):
            rect(WHITE, spec, m - 0.04, m + 0.04, RIDGE + 0.42, RIDGE + 0.95, 0.035)
    frustum(COPPER, RIDGE + 1.1, RIDGE + 1.5, TB + 0.12, T)               # sloped weathering
    T0, T1 = RIDGE + 1.5, RIDGE + 4.3                                     # clock stage
    B(WHITE, 0, 0, T0 - 0.02, 2 * T, 2 * T, T1 - T0 + 0.02)
    frustum(WHITE, T1, T1 + 0.25, T, T + 0.2)                             # cornice
    B(LEAD, 0, 0, T1 + 0.25, 2 * T + 0.4, 2 * T + 0.4, 0.1)               # leaded top of the clock stage
    tfaces = [face_spec(0, T, 1, 0, 0, 1), face_spec(0, -T, -1, 0, 0, -1),
              face_spec(T, 0, 0, -1, 1, 0), face_spec(-T, 0, 0, 1, -1, 0)]
    zc, rd = T0 + 1.4, 0.9
    for spec in tfaces:
        for kk in (-1, 1):                                                # corner pilasters
            rect(WHITE, spec, kk * T - (0.16 if kk > 0 else 0), kk * T + (0.16 if kk < 0 else 0), T0, T1, 0.03)
        n = 16
        ring = [(rd * math.cos(2 * math.pi * i / n), zc + rd * math.sin(2 * math.pi * i / n)) for i in range(n)]
        plate(GOLD, spec, [(x * 1.08, zc + (z - zc) * 1.08) for x, z in ring], 0.03)
        plate(DIAL, spec, ring, 0.05)
        for i in range(12):                                               # gilt hour marks
            a = 2 * math.pi * i / 12
            c, sn = math.cos(a), math.sin(a)
            rect(GOLD, spec, c * 0.76 - 0.03, c * 0.76 + 0.03, zc + sn * 0.76 - 0.06, zc + sn * 0.76 + 0.06, 0.06)
        (cu, cv), (tu, tv), (nu, nv) = spec

        def tp(s, z, d=0.075):
            return W3(cu + tu * s + nu * d, cv + tv * s + nv * d, z)
        beam(GOLD, tp(0, zc), tp(0, zc + 0.68), 0.05, 0.02)               # hands, touching the dial
        beam(GOLD, tp(0, zc), tp(0.4, zc - 0.2), 0.05, 0.02)
    # open bell stage: four curved brackets from the corners carry a small swept cap; the bell hangs beneath it
    zb, zt = T1 + 0.35, T1 + 2.3
    for su in (-1, 1):
        for sv in (-1, 1):
            pts = []
            for j in range(6):
                t = j / 5
                r = 1.25 + 0.25 * math.sin(math.pi * t) - 0.7 * t
                pts.append(W3(su * r, sv * r, zb + (zt - zb) * t))
            for a, b in zip(pts, pts[1:]):
                beam(WHITE, a, b, 0.13)
    B(WHITE, 0, 0, zt, 1.3, 1.3, 0.2)                                     # cap cornice
    frustum(LEAD, zt + 0.2, zt + 0.42, 0.72, 0.4)                         # swept cap
    frustum(LEAD, zt + 0.42, zt + 0.8, 0.4, 0.06)
    x, y = P(0, 0)
    cyl(DARK, x, y, zt - 0.3, 0.32, 0.05, 6)                              # bell hanger
    cyl("#9a7a3a", x, y, zt - 0.85, 0.56, 0.36, 8, r_top=0.16)            # the bell
    cyl(GOLD, x, y, zt + 0.78, 0.3, 0.16, 6, r_top=0.1)                   # gilt ball
    vz = zt + 1.06
    cyl(DARK, x, y, vz, 1.5, 0.035, 4)
    beam(DARK, W3(-0.45, 0, vz + 0.8), W3(0.45, 0, vz + 0.8), 0.03)       # compass arms
    beam(DARK, W3(0, -0.45, vz + 0.8), W3(0, 0.45, vz + 0.8), 0.03)
    beam(GOLD, W3(0, -0.55, vz + 1.2), W3(0, 0.65, vz + 1.2), 0.05, 0.12)  # arrow, through the rod
    beam(GOLD, W3(0, -0.6, vz + 1.05), W3(0, -0.4, vz + 1.35), 0.03, 0.2)  # tail fin

    cam = CAM or (F.x * 0.9 + E.x * 0.85, F.y * 0.9 + E.y * 0.85, 0.5)
    return finish("dockyard_clocktower", cam=cam, lens=50)


try:
    info = build()
    with open(LOG, "w") as f:
        f.write("%s\nE=(%.4f,%.4f) F=(%.4f,%.4f) LEN=%.2f WID=%.2f\nDONE\n" % (info, E.x, E.y, F.x, F.y, LEN, WID))
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
