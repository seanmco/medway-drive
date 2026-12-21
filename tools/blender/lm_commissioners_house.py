# Commissioner's House, Historic Dockyard Chatham (1704): the oldest intact naval building in England.
# Three storeys of red brick over a stone plinth, seven bays of six-over-six sashes on the long fronts,
# white stone bands at the floors, a white timber cornice, a shallow hipped slate roof with dormers and
# tall end stacks; a white painted porch on the entrance (west, river) front.
# Built on the mapped OpenStreetMap footprint (data/tiles/t_-1_-1.json): ground 5.5 m, eaves 11.3 m,
# roof 14.2 m above ground. Look from the owner's Gemini render (docs/gemini/landmarks/commissioners_house.png)
# checked against photographs.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_commissioners_house.py
# (log: tools/blender/commissioners_house.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "commissioners_house.log")

OX, OZ, Y0 = -231.25, -396.2, 5.1
# mapped footprint (game x, z); D-A is the entrance (west) front
FOOT = [(-231.8, -408.8), (-220.4, -402.8), (-230.7, -383.6), (-242.1, -389.6)]

BRICK, BRICK_DK, STONE, WHITE = "ch_brick_red", "ch_brick_old", "ch_ashlar_lt", "#efede6"
SLATE, LEAD, GLASS, RUBBED = "ch_slate", "#5b6066", "#1b2228", "#b4573c"

EAVES = 11.7            # top of brick wall above Y0 (mapped 11.3 m + 0.4 m sunk)
CORN = 11.98            # top of cornice / roof eaves line
RIDGE = 14.6            # mapped roof top (14.2 m + 0.4 m)
OVER = 0.42             # roof overhang beyond the wall face


def G(p):
    return Vector((p[0] - OX, -(p[1] - OZ)))


A, Bp, C, D = [G(p) for p in FOOT]
CEN = (A + Bp + C + D) / 4
E = ((C - Bp) + (D - A)).normalized()            # along the long axis
LEN = ((C - Bp).length + (D - A).length) / 2
WID = ((Bp - A).length + (C - D).length) / 2
F = Vector((-E.y, E.x))
if F.dot(((A + D) / 2) - CEN) < 0:                # F points out of the entrance front
    F = -F
ROT = math.atan2(E.y, E.x)
HL, HW = LEN / 2, WID / 2


def P(u, v):
    q = CEN + E * u + F * v
    return (q.x, q.y)


def B(key, u, v, z0, su, sv, sz):
    """Box centred at local (u, v), su along the house, sv across it."""
    x, y = P(u, v)
    return box(key, x, y, z0, su, sv, sz, ROT)


def polyL(key, verts, faces, closed=True):
    """Polygon mesh from local (u, v, z) points; normals made consistent (outward) for closed solids."""
    ob = poly(key, [(*P(u, v), z) for u, v, z in verts], faces)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
    return ob


# the four wall faces: (centre u, centre v, tangent (u, v), outward normal (u, v), half length)
FACES = {
    "front": ((0, HW), (1, 0), (0, 1), HL),
    "back": ((0, -HW), (-1, 0), (0, -1), HL),
    "north": ((HL, 0), (0, -1), (1, 0), HW),
    "south": ((-HL, 0), (0, 1), (-1, 0), HW),
}


def fpt(face, s, d):
    (cu, cv), (tu, tv), (nu, nv), _ = FACES[face]
    return (cu + tu * s + nu * d, cv + tv * s + nv * d)


def quad(key, face, s0, s1, z0, z1, d):
    """A flat panel on a wall face, d metres proud, facing outward."""
    pts = [fpt(face, s0, d), fpt(face, s1, d)]
    v = [(*pts[0], z0), (*pts[1], z0), (*pts[1], z1), (*pts[0], z1)]
    w = [Vector((*P(a, b), z)) for a, b, z in v]
    n = (w[1] - w[0]).cross(w[3] - w[0])
    nu, nv = FACES[face][2]
    out = E * nu + F * nv
    if n.x * out.x + n.y * out.y < 0:
        v = list(reversed(v))
    return polyL(key, v, [(0, 1, 2, 3)], closed=False)


def fbox(key, face, s, d, z0, w, depth, h):
    """Box against a wall face: w along the face, `depth` out from it starting d proud."""
    u, v = fpt(face, s, d + depth / 2)
    if face in ("front", "back"):
        return B(key, u, v, z0, w, depth, h)
    return B(key, u, v, z0, depth, w, h)


def window(face, s, z0, w, h, panes=True):
    quad(GLASS, face, s - w / 2, s + w / 2, z0, z0 + h, 0.02)
    t = 0.09
    quad(WHITE, face, s - w / 2, s - w / 2 + t, z0, z0 + h, 0.045)
    quad(WHITE, face, s + w / 2 - t, s + w / 2, z0, z0 + h, 0.045)
    quad(WHITE, face, s - w / 2, s + w / 2, z0 + h - t, z0 + h, 0.045)
    quad(WHITE, face, s - w / 2, s + w / 2, z0, z0 + t, 0.045)
    if panes:
        b = 0.035
        for k in (-1, 1):
            quad(WHITE, face, s + k * w / 6 - b / 2, s + k * w / 6 + b / 2, z0, z0 + h, 0.04)
        for fz in (0.25, 0.5, 0.75):
            zz = z0 + h * fz
            quad(WHITE, face, s - w / 2, s + w / 2, zz - (0.03 if fz == 0.5 else 0.018), zz + (0.03 if fz == 0.5 else 0.018), 0.04)
    # stone sill and a gauged (rubbed) brick flat arch over the window
    fbox(STONE, face, s, 0.0, z0 - 0.12, w + 0.24, 0.12, 0.12)
    quad(RUBBED, face, s - w / 2 - 0.12, s + w / 2 + 0.12, z0 + h, z0 + h + 0.32, 0.025)


# storey window rows (bottom, height)
ROWS = [(1.35, 2.15), (4.95, 2.15), (8.55, 1.75)]
BAY = LEN / 7.6


def build():
    reset()
    # walls, plinth, bands, corner pilasters
    B(BRICK, 0, 0, 0, LEN, WID, EAVES)
    B(STONE, 0, 0, -0.3, LEN + 0.12, WID + 0.12, 1.05)
    for z in (4.2, 7.8):
        B(WHITE, 0, 0, z, LEN + 0.14, WID + 0.14, 0.26)
    # pilaster strips (proud of the wall) at the corners
    for su in (-1, 1):
        for sv in (-1, 1):
            B(BRICK_DK, su * (HL - 0.35), sv * (HW + 0.025), 0.75, 0.7, 0.05, EAVES - 1.05)
            B(BRICK_DK, su * (HL + 0.025), sv * (HW - 0.35), 0.75, 0.05, 0.7, EAVES - 1.05)
    # cornice: frieze, bed moulding and projecting crown
    B(WHITE, 0, 0, EAVES - 0.4, LEN + 0.12, WID + 0.12, 0.4)
    B(WHITE, 0, 0, EAVES - 0.05, LEN + 0.45, WID + 0.45, 0.17)
    B(WHITE, 0, 0, EAVES + 0.12, LEN + 2 * OVER + 0.1, WID + 2 * OVER + 0.1, CORN - EAVES - 0.12)

    # hipped roof (closed solid) at about 33 degrees, rising to a lead flat at the mapped roof height
    ou, ov = HL + OVER, HW + OVER
    h = 4.0
    iu, iv = ou - h, ov - h
    rv = [(-ou, -ov, CORN), (ou, -ov, CORN), (ou, ov, CORN), (-ou, ov, CORN),
          (-iu, -iv, RIDGE), (iu, -iv, RIDGE), (iu, iv, RIDGE), (-iu, iv, RIDGE)]
    polyL(SLATE, rv, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)])
    B(LEAD, 0, 0, RIDGE - 0.03, 2 * iu + 0.1, 2 * iv + 0.1, 0.08)      # lead flat with a raised roll edge
    k = (RIDGE - CORN) / h                                            # roof slope (rise per metre in)

    # dormers on both long slopes: white cheeks, sash, small pedimented slate roof
    for side in (1, -1):
        for i in range(5):
            du = (i - 2) * LEN / 7.0
            vf = side * (HW - 0.55)
            dz0, dz1 = CORN + 0.2, CORN + 1.55
            depth = (dz1 - CORN) / k - (OVER + 0.55) + 0.25
            B(WHITE, du, vf - side * depth / 2, dz0, 1.3, depth, dz1 - dz0)
            face = "front" if side == 1 else "back"
            # window on the dormer face (dormer face is at v = vf)
            s = du if side == 1 else -du
            dface_d = vf - side * HW          # signed offset of the dormer face from the wall face
            d = dface_d * side
            quad(GLASS, face, s - 0.38, s + 0.38, dz0 + 0.2, dz0 + 1.12, d + 0.02)
            for a, b2, z0, z1 in ((-0.38, -0.32, dz0 + 0.2, dz0 + 1.12), (0.32, 0.38, dz0 + 0.2, dz0 + 1.12),
                                  (-0.38, 0.38, dz0 + 0.63, dz0 + 0.69), (-0.02, 0.02, dz0 + 0.2, dz0 + 1.12)):
                quad(WHITE, face, s + a, s + b2, z0, z1, d + 0.04)
            # pitched dormer roof, ridge running back into the main roof
            hw, rz = 0.78, dz1 + 0.55
            r0, r1 = vf + side * 0.12, vf - side * ((rz - CORN) / k - (OVER + 0.55) + 0.1)
            polyL(SLATE, [(du - hw, r0, dz1 - 0.05), (du + hw, r0, dz1 - 0.05), (du, r0, rz),
                          (du - hw, r1, dz1 - 0.05), (du + hw, r1, dz1 - 0.05), (du, r1, rz)],
                  [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
            # white pediment face under the dormer roof
            polyL(WHITE, [(du - 0.66, vf + side * 0.02, dz1), (du + 0.66, vf + side * 0.02, dz1), (du, vf + side * 0.02, rz - 0.08),
                          (du - 0.66, vf - side * 0.1, dz1), (du + 0.66, vf - side * 0.1, dz1), (du, vf - side * 0.1, rz - 0.08)],
                  [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])

    # tall end stacks, two at each end, corbelled caps and pots
    for su in (-1, 1):
        for sv in (-1, 1):
            u, v = su * (HL - 1.35), sv * 2.3
            B(BRICK, u, v, EAVES, 1.0, 1.5, 17.3 - EAVES)
            B(BRICK_DK, u, v, 17.3, 1.2, 1.7, 0.3)
            for j in (-1, 1):
                x, y = P(u, v + j * 0.38)
                cyl("#a5512f", x, y, 17.6, 0.7, 0.17, 8)

    # windows: seven bays on the long fronts, two a floor on the ends
    for face in ("front", "back"):
        for i in range(7):
            s = (i - 3) * BAY
            for r, (z0, hh) in enumerate(ROWS):
                if face == "front" and i == 3 and r == 0:
                    continue
                window(face, s, z0, 1.15, hh)
        # basement lights in the plinth (real ground is 0.4 m above Y0, so keep them above it)
        for i in range(7):
            if face == "front" and i == 3:
                continue
            quad(GLASS, face, (i - 3) * BAY - 0.45, (i - 3) * BAY + 0.45, 0.42, 0.68, 0.08)
    for face in ("north", "south"):
        for sv in (-1, 1):
            for z0, hh in ROWS:
                window(face, sv * HW * 0.42, z0, 1.05, hh)

    # entrance (west) front: panelled door, fanlight, white porch on two columns, stone steps
    quad("#283a30", "front", -0.65, 0.65, 0.75, 3.05, 0.03)
    quad(GLASS, "front", -0.6, 0.6, 3.15, 3.7, 0.03)
    quad(WHITE, "front", -0.85, 0.85, 3.05, 3.15, 0.05)
    for a in (-0.85, 0.75):
        quad(WHITE, "front", a, a + 0.1, 0.75, 3.7, 0.05)
    pv = HW + 1.75
    for su in (-1, 1):
        x, y = P(su * 1.35, pv)
        cyl(WHITE, x, y, 0.75, 3.05, 0.17, 10)
        fbox(WHITE, "front", su * 1.35, 0.0, 0.75, 0.42, 0.22, 3.05)       # pilasters on the wall
        B(WHITE, su * 1.35, pv, 0.75, 0.45, 0.45, 0.15)                   # column bases
    B(WHITE, 0, HW + 1.0, 3.8, 3.4, 2.0, 0.5)                             # entablature
    B(LEAD, 0, HW + 1.0, 4.3, 3.55, 2.15, 0.07)                           # lead flat
    B(STONE, 0, HW + 1.1, -0.3, 3.6, 2.2, 1.05)                           # top landing
    B(STONE, 0, HW + 2.375, -0.3, 3.4, 0.35, 0.8)                         # steps down to the yard
    B(STONE, 0, HW + 2.725, -0.3, 3.2, 0.35, 0.55)

    return finish("commissioners_house", cam=(F.x + 0.75 * E.x, F.y + 0.75 * E.y, 0.55), lens=50)


try:
    info = build()
    with open(LOG, "w") as f:
        f.write("%s\nE=(%.4f,%.4f) F=(%.4f,%.4f) LEN=%.2f WID=%.2f\nDONE\n" % (info, E.x, E.y, F.x, F.y, LEN, WID))
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
