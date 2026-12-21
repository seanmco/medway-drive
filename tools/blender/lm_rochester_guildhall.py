# Rochester Guildhall (1687), High Street, Rochester - now the Guildhall Museum - on its mapped
# OpenStreetMap outline. The front is recessed behind its neighbours: an open arcade of white Tuscan
# columns carrying a white entablature, dark red-brown brick above with four tall sashes, stone quoins,
# keystones and a carved cartouche, a white modillion cornice and a segmental pediment with a pale blue
# tympanum carrying the arms; a hipped tile roof with side dormers and a lead-domed cupola under the
# gilded ship weather vane (1780). Left: a lower two-storey brick wing with a hipped roof, dormer and
# chimney (as in the owner's Gemini image); right: the narrow three-storey building on the street line
# that is part of the same mapped outline.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_rochester_guildhall.py
# (log: tools/blender/rochester_guildhall.log)
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, hip_roof, gable_roof, prism, finish, reset

LOG = os.path.join(kit.HERE, "rochester_guildhall.log")

OX, OZ, Y0 = -1880.0, -100.0, 6.8
# mapped footprint (game x, z), first point first
FOOT = [(-1870.1, -92.5), (-1868.0, -88.8), (-1882.1, -81.9), (-1884.0, -85.2), (-1879.6, -87.8), (-1887.1, -100.7),
        (-1890.5, -99.1), (-1893.7, -104.6), (-1871.9, -117.8), (-1868.3, -112.6), (-1871.7, -110.4), (-1870.0, -108.2),
        (-1868.1, -109.4), (-1859.3, -95.1), (-1860.5, -94.4), (-1862.2, -97.2)]
E, F = Vector((-1879.6, -87.8)), Vector((-1887.1, -100.7))   # ends of the recessed Guildhall front
C = (E + F) * 0.5
AH = (E - F).normalized()                 # "a": along the front, left to right seen from the street
DH = Vector((AH.y, -AH.x))                # "d": into the building
if (Vector((-1890.0, -92.0)) - C).dot(DH) > 0:
    DH = -DH

BRICK, WING, NEXT = "ch_brick_old", "ch_brick_red", "ch_brick_red"
STONE, WHITE, TILE, SLATE = "ch_ashlar_lt", "#ecebe4", "ch_tile", "ch_slate"
SKY, GOLD, LEAD, DARK, GLASS = "#a9c4d6", "#c9a227", "#4a4f55", "#2b2622", "glass"


def wbox(key, face, P, u, off, z0, su, so, sz):
    """A box on a wall: face '-y' / '+y' (plane d = P) or '-x' / '+x' (plane a = P); u along the wall,
    `off` = distance of its centre out from the wall plane, so thick."""
    if face == "-y":
        return box(key, u, P - off, z0, su, so, sz)
    if face == "+y":
        return box(key, u, P + off, z0, su, so, sz)
    if face == "-x":
        return box(key, P - off, u, z0, so, su, sz)
    return box(key, P + off, u, z0, so, su, sz)


def win(face, P, u, z0, w, h, bars=(1, 2), frame=WHITE, sill=STONE, head=None, key=False):
    wbox(GLASS, face, P, u, 0.015, z0, w, 0.03, h)
    t = 0.08
    for du in (-w / 2 + t / 2, w / 2 - t / 2):
        wbox(frame, face, P, u + du, 0.05, z0, t, 0.06, h)
    for zz in (z0, z0 + h - t):
        wbox(frame, face, P, u, 0.05, zz, w, 0.06, t)
    for i in range(1, bars[0] + 1):
        wbox(frame, face, P, u - w / 2 + w * i / (bars[0] + 1), 0.045, z0, 0.04, 0.04, h)
    for i in range(1, bars[1] + 1):
        wbox(frame, face, P, u, 0.045, z0 + h * i / (bars[1] + 1) - 0.025, w, 0.04, 0.05)
    if sill:
        wbox(sill, face, P, u, 0.1, z0 - 0.12, w + 0.3, 0.2, 0.12)
    if head:
        wbox(head, face, P, u, 0.06, z0 + h, w + 0.3, 0.12, 0.3)
    if key:
        wbox(STONE, face, P, u, 0.1, z0 + h - 0.05, 0.4, 0.2, 0.6)


def door(face, P, u, z0, w, h, col="#3a2a1e"):
    wbox(col, face, P, u, 0.03, z0, w, 0.06, h)
    wbox(WHITE, face, P, u, 0.06, z0 + h, w + 0.3, 0.1, 0.2)
    for du in (-w / 2 - 0.08, w / 2 + 0.08):
        wbox(WHITE, face, P, u + du, 0.06, z0, 0.16, 0.1, h)


def build():
    reset()
    # ---------------------------------------------------------------- Guildhall main block
    A0, A1 = -7.46, 7.46
    DB = 20.9          # back wall
    FW = 0.25          # first-floor brick face
    ARC = 5.5          # depth of the open arcade
    ENT, CORN, CTOP = 4.2, 10.8, 11.3
    # The mapped outline has a 2.1 x 2.5 m notch at the back-left corner (open yard, no other building
    # mapped there). The hipped roof is rectangular, so the walls fill that notch rather than leave the
    # roof corner overhanging open air.
    upper = [(A0, FW), (A1, FW), (A1, 21.03), (-5.43, 20.8), (A0, 20.75)]
    prism(BRICK, upper, ENT, CORN)
    lower = [(A0, ARC), (A1, ARC), (A1, 21.03), (-5.43, 20.8), (A0, 20.75)]
    prism(BRICK, lower, -0.6, ENT)
    # arcade: paving, soffit, back wall door and windows, columns, entablature
    box("ch_paving", 0, ARC / 2, -0.6, A1 - A0, ARC, 0.62)
    box(WHITE, 0, (ARC + 0.9) / 2, ENT - 0.12, A1 - A0, ARC - 0.9, 0.12)
    door("-y", ARC, 0, 0, 1.6, 2.9)
    for u in (-4.2, 4.2):
        win("-y", ARC, u, 1.0, 1.3, 2.2)
    box(WHITE, 0, 0.45, ENT - 0.34, A1 - A0 + 0.2, 0.95, 0.7)            # entablature over the columns
    box(WHITE, 0, 0.35, ENT + 0.36, A1 - A0 + 0.3, 0.6, 0.2)             # its cornice / stone band
    for row, us in ((0.45, (-6.95, -4.3, -3.7, -1.35, -0.75, 0.75, 1.35, 3.7, 4.3, 6.95)),
                    (3.1, (-4.0, -1.05, 1.05, 4.0))):
        for u in us:
            box(WHITE, u, row, 0.0, 0.56, 0.56, 0.26)
            cyl(WHITE, u, row, 0.26, ENT - 0.34 - 0.26 - 0.16, 0.21, 10, 0.18)
            box(WHITE, u, row, ENT - 0.34 - 0.16, 0.5, 0.5, 0.16)
    # first floor front: rusticated stone quoins, four tall sashes with keystones and aprons, cartouche
    for e in (-1, 1):
        for r in range(9):
            wide = 0.75 if r % 2 == 0 else 0.5
            wbox(STONE, "-y", FW, e * (A1 - wide / 2), 0.04, ENT + 0.56 + r * 0.67, wide, 0.1, 0.62)
        for u in (2.2, 5.3):
            win("-y", FW, e * u, 5.5, 1.45, 3.5, bars=(2, 3), key=True)
            wbox(STONE, "-y", FW, e * u, 0.06, 4.75, 1.3, 0.1, 0.6)        # apron
    wbox(STONE, "-y", FW, 0, 0.08, 6.0, 0.95, 0.16, 1.9)                  # cartouche
    wbox(STONE, "-y", FW, 0, 0.16, 6.3, 0.6, 0.1, 1.2)
    wbox(GOLD, "-y", FW, 0, 0.22, 6.6, 0.35, 0.04, 0.55)
    wbox(STONE, "-y", FW, 0, 0.1, 8.4, 0.8, 0.2, 0.9)                     # plaque above
    # cornice round the block, modillions along the front
    box(WHITE, 0, (DB + FW) / 2, CORN, A1 - A0 + 0.6, DB - FW + 0.6, CTOP - CORN)
    box(WHITE, 0, (DB + FW) / 2, CORN - 0.18, A1 - A0 + 0.24, DB - FW + 0.24, 0.18)
    for i in range(25):
        box(WHITE, (i - 12) * 0.6, FW - 0.2, CORN - 0.2, 0.16, 0.32, 0.2)
    # hipped tile roof
    hip_roof(TILE, A0, A1, FW, DB, CTOP, 4.4, over=0.25)
    # segmental pediment: blue tympanum, white moulding, arms; a tiled "barrel" behind it
    cz, s = CTOP, 1.9
    R = (4.3 ** 2 + s ** 2) / (2 * s)
    zc = cz + s - R
    half = math.asin(4.3 / R)
    N = 12
    arc = [(R * math.sin(-half + 2 * half * i / N), zc + R * math.cos(-half + 2 * half * i / N)) for i in range(N + 1)]

    def slab(key, d0, d1, pts):
        v = [(x, d0, z) for x, z in pts] + [(x, d1, z) for x, z in pts]
        n = len(pts)
        f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        for i in range(n):
            j = (i + 1) % n
            f.append((i, n + i, n + j, j))
        ob = poly(key, v, f)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        return ob

    slab(SKY, FW - 0.1, FW + 0.25, arc)
    slab(TILE, FW + 0.25, 3.6, arc)
    Ro = R + 0.12
    for i in range(N):
        a0 = -half - 0.02 + (2 * half + 0.04) * i / N
        a1 = -half - 0.02 + (2 * half + 0.04) * (i + 1) / N
        beam(WHITE, (Ro * math.sin(a0), FW - 0.05, zc + Ro * math.cos(a0)),
             (Ro * math.sin(a1), FW - 0.05, zc + Ro * math.cos(a1)), 0.4, 0.3)
    wbox(WHITE, "-y", FW - 0.1, 0, 0.05, cz + 0.15, 1.5, 0.1, 1.35)       # arms: white cartouche
    wbox(GOLD, "-y", FW - 0.1, 0, 0.12, cz + 0.35, 0.8, 0.06, 0.9)        # gilded shield
    for e in (-1, 1):
        wbox(WHITE, "-y", FW - 0.1, e * 0.85, 0.1, cz + 0.2, 0.3, 0.08, 0.9)
    # side dormers on the hipped roof (right side shows above the low annex; both for symmetry)
    for e in (-1, 1):
        for d in (8.0, 12.5, 16.5):
            xf = e * 6.9
            xb = e * 4.4
            box(WHITE, (xf + xb) / 2, d, 11.3, abs(xf - xb), 1.4, 1.4)
            win("+x" if e > 0 else "-x", xf, d, 11.68, 0.8, 0.8, bars=(1, 1), sill=None)
            gable_roof(TILE, min(xf, xb), max(xf, xb), d - 0.7, d + 0.7, 12.7, 0.45, over=0.12, xover=0.1)
    # cupola: lead base, white lantern posts, lead dome, gilded ball and the ship vane
    cd = 9.0
    box(LEAD, 0, cd, 14.5, 2.4, 2.4, 1.9)
    box(WHITE, 0, cd, 16.4, 2.6, 2.6, 0.2)
    box(DARK, 0, cd, 16.6, 1.7, 1.7, 1.8)
    for ex in (-1, 1):
        for ey in (-1, 1):
            box(WHITE, ex * 0.95, cd + ey * 0.95, 16.6, 0.32, 0.32, 1.8)
        for k in (0, 1):
            # arched heads of the openings, all four sides
            box(WHITE, ex * 0.88, cd, 18.0, 0.12, 1.6, 0.4) if k == 0 else box(WHITE, 0, cd + ex * 0.88, 18.0, 1.6, 0.12, 0.4)
    box(WHITE, 0, cd, 18.4, 2.5, 2.5, 0.22)
    cyl(LEAD, 0, cd, 18.62, 0.35, 1.2, 12, 1.15)
    cyl(LEAD, 0, cd, 18.97, 0.4, 1.15, 12, 0.85)
    cyl(LEAD, 0, cd, 19.37, 0.35, 0.85, 12, 0.3)
    cyl(LEAD, 0, cd, 19.72, 0.3, 0.3, 8, 0.12)
    cyl(GOLD, 0, cd, 20.02, 0.25, 0.16, 8, 0.05)
    cyl(GOLD, 0, cd, 20.27, 0.4, 0.04, 6)
    h = 20.67
    box(GOLD, 0, cd, h, 0.36, 1.5, 0.28)                                   # hull (bow to -y)
    box(GOLD, 0, cd + 0.7, h + 0.2, 0.3, 0.4, 0.3)                        # stern castle
    beam(GOLD, (0, cd - 0.75, h + 0.2), (0, cd - 1.3, h + 0.45), 0.04)    # bowsprit
    for i in range(3):
        y = cd + (i - 1) * 0.48
        mh = 1.45 if i == 1 else 1.15
        box(GOLD, 0, y, h + 0.28, 0.05, 0.05, mh)
        box(GOLD, 0, y, h + 0.5, 0.04, 0.5, 0.34)
        box(GOLD, 0, y, h + 0.95, 0.04, 0.4, 0.26)
    # back wall: tall windows; right side above the annex
    for u in (-4.6, -1.6, 1.6, 4.6):
        if u > -5.0:
            win("+y", 20.8 + (u + 5.43) / 12.89 * 0.23 + 0.01, u, 5.6, 1.3, 3.2, bars=(2, 3), key=True)
    for d in (12.5, 16.5):
        win("+x", A1, d, 6.6, 1.3, 2.9, bars=(2, 3), key=True)
    # low rear annex on the right (flat lead roof)
    ann = [(A1, 10.58), (8.17, 10.58), (8.08, 19.77), (11.36, 19.83), (11.35, 21.22), (A1, 21.03)]
    prism(BRICK, ann, -0.6, 6.0)
    prism(LEAD, ann, 6.0, 6.25)

    # ---------------------------------------------------------------- left wing
    W0, W1, WF, WB, WE = -14.15, A0, -3.75, 21.9, 8.0
    wing = [(W0, WF), (-7.79, -3.74), (W1, 0.0), (W1, 18.3), (-8.11, 18.19), (-8.30, 22.23), (-14.60, 21.74)]
    prism(WING, wing, -0.6, WE)
    prism(WHITE, wing, WE, WE + 0.4)        # closes the eaves where the slanted west wall passes the box below
    box(WHITE, (W0 + W1) / 2, (WF + WB) / 2, WE, W1 - W0 + 0.5, WB - WF + 0.5, 0.4)
    box(STONE, (W0 + W1) / 2, (WF + WB) / 2, 3.9, W1 - W0 + 0.12, WB - WF + 0.12, 0.25)   # string course
    hip_roof(TILE, W0 - 0.2, W1, WF, WB, WE + 0.4, 3.0, over=0.3)
    for e, x in ((-1, W0), (1, -7.79)):
        for r in range(11):
            wide = 0.7 if r % 2 == 0 else 0.45
            wbox("#8e4632", "-y", WF, x - e * wide / 2, 0.03, r * 0.72, wide, 0.08, 0.66)
    for u in (-12.5, -9.6):
        win("-y", WF, u, 0.9, 1.05, 2.3, bars=(1, 2))
        win("-y", WF, u, 4.9, 1.05, 2.3, bars=(1, 2), key=True)
    for d in (0.5, 4.8, 9.1, 13.4, 17.7):
        sx = W0 - 0.45 * (d - WF) / 25.5
        win("-x", sx, d, 0.9, 1.05, 2.3, bars=(1, 2))
        win("-x", sx, d, 4.9, 1.05, 2.3, bars=(1, 2), key=True)
    # dormer on the front hip and a chimney stack
    dc = (W0 + W1) / 2
    # face near the eaves (hip surface there is ~8.5) so the whole window clears the roof
    box(WING, dc, -2.4, WE + 0.2, 1.5, 2.4, 1.4)
    win("-y", -3.6, dc, WE + 0.55, 0.9, 0.95, bars=(1, 1), sill=None)
    gable_roof(TILE, dc - 0.75, dc + 0.75, -3.6, -1.2, WE + 1.6, 0.6, over=0.12, xover=0.1, axis="y")
    box(WING, -8.6, 3.0, WE, 1.1, 0.9, 4.0)
    box(STONE, -8.6, 3.0, WE + 4.0, 1.3, 1.1, 0.18)
    for k in (-0.25, 0.25):
        cyl("#a85c3e", -8.6 + k, 3.0, WE + 4.18, 0.5, 0.12, 8)

    # ---------------------------------------------------------------- right building on the street line
    rb = [(7.50, -5.11), (11.30, -5.13), (12.43, 10.53), (8.17, 10.58), (A1, 10.58), (A1, 0.0)]
    RT = 10.2
    prism(NEXT, rb, -0.6, RT)
    prism(WHITE, [(7.4, -5.3), (11.4, -5.3), (11.48, -4.2), (7.4, -4.2)], RT - 0.4, RT)  # front cornice
    prism("#3e4247", rb, RT, RT + 0.12)
    hip_roof(SLATE, 7.9, 11.4, -4.7, 10.1, RT + 0.12, 1.8, over=0.0)
    win("-y", -5.16, 10.0, 0.7, 1.4, 2.4, bars=(2, 1), sill=None)          # shop window
    door("-y", -5.16, 8.3, 0.0, 1.0, 2.6)
    wbox(DARK, "-y", -5.16, 9.3, 0.08, 3.0, 3.8, 0.14, 0.55)               # fascia
    for z in (4.2, 7.3):
        for u in (8.45, 10.2):
            win("-y", -5.16, u, z, 0.95, 2.0, bars=(1, 2), key=True)
    for z in (4.2, 7.3):                                                    # side wall facing the arcade
        win("-x", 7.47, -2.6, z, 0.95, 2.0, bars=(1, 2))

    # ---------------------------------------------------------------- local (a, d) -> Blender (game x - OX, -(game z - OZ))
    aw = Vector((AH.x, -AH.y, 0.0))
    dw = Vector((DH.x, -DH.y, 0.0))
    t = Vector((C.x - OX, -(C.y - OZ), 0.0))
    M = Matrix(((aw.x, dw.x, 0, t.x), (aw.y, dw.y, 0, t.y), (0, 0, 1, 0), (0, 0, 0, 1)))
    flip = M.to_3x3().determinant() < 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(M)
            if flip:
                ob.data.flip_normals()
    cam = (-dw * 1.0 - aw * 0.4)
    return finish("rochester_guildhall", cam=(cam.x, cam.y, 0.38), lens=50), flip


try:
    info, flip = build()
    # footprint in local (a, d) for checking
    lines = [info, "flip=%s" % flip]
    for p in FOOT:
        q = Vector(p) - C
        lines.append("  %8.2f %8.2f  a=%6.2f d=%6.2f" % (p[0], p[1], q.dot(AH), q.dot(DH)))
    with open(LOG, "w") as f:
        f.write("\n".join(lines) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
