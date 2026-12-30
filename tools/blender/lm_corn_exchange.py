# Corn Exchange (1706), High Street, Rochester - built at the expense of Sir Cloudesley Shovell - on the two
# mapped OpenStreetMap outlines it stands on (Ole Rochester and its narrow neighbour, tile -2_-1), laid out as
# in the old box builder LmRochester._corn_exchange(): a 12.5 m red-brick front facing the High Street with
# white rusticated quoins and a stone band; a central round-arched doorway with a fanlight between stone
# pilasters under an entablature and a swan-necked pediment, with a medallion and tablet above; a round-headed
# window either side; four tall sashes with keystones on the first floor; a white modillion cornice and a
# full-width pediment with a brick tympanum and an oculus; a slate roof behind; a white cupola with a lead
# dome and a gilded vane; and the round white clock (1771) hung on an iron bracket over the pavement,
# centred above the door, its two dials facing up and down the street. Behind the front block the long
# hall runs back over the rest of the mapped outline (brick, slate gable roof, flat roof at the back).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_corn_exchange.py
# (log: tools/blender/corn_exchange.log)
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, arch, gable_roof, gable_end, prism, finish, reset

LOG = os.path.join(kit.HERE, "corn_exchange.log")

OX, OZ, Y0 = -1820.0, -10.0, 6.0
# union of the two mapped outlines (game x, z): the front runs F0 -> F1 along the High Street; the 1 m jog
# where the two outlines meet on the street line is straightened to the facade line.
FOOT = [(-1836.9, -8.7), (-1829.6, 1.5), (-1817.4, -5.7), (-1805.5, -11.9), (-1802.2, -13.8), (-1806.0, -20.4),
        (-1808.5, -19.3), (-1810.5, -22.2), (-1816.2, -18.5), (-1817.4, -20.6)]
F0, F1 = Vector(FOOT[0]), Vector(FOOT[1])
C = (F0 + F1) * 0.5
AH = (F1 - F0).normalized()               # "a": along the front, left to right seen from the street
DH = Vector((AH.y, -AH.x))                # "d": into the building
if (Vector((-1815.0, -12.0)) - C).dot(DH) < 0:
    DH = -DH


def loc(p):
    q = Vector(p) - C
    return (q.dot(AH), q.dot(DH))


LF = [loc(p) for p in FOOT]

BRICK, BACK = "rc_corn", "rc_corn_dk"
QUOIN = "rc_corn_dk"                    # rusticated corners are dark red brick, not stone (street picture 10)
STONE, WHITE, SLATE = "#e9e1cc", "#ecebe4", "ch_slate"      # painted dressings: clean cream-white, no stone pattern
LEAD, GOLD, IRON, DARK, GLASS = "#4a4f55", "#c9a227", "#1b1b1d", "#2b2622", "glass"
DOORC, DIAL = "#e4e0d4", "#f4f1e6"


def wbox(key, u, off, z0, su, so, sz):
    """A box on the front wall (plane d = 0, facing -y): u along it, `off` = centre distance out from it."""
    return box(key, u, -off, z0, su, so, sz)


def win(u, z0, w, h, bars=(1, 2), frame=WHITE, sill=STONE, key=False):
    wbox(GLASS, u, 0.015, z0, w, 0.03, h)
    t = 0.08
    for du in (-w / 2 + t / 2, w / 2 - t / 2):
        wbox(frame, u + du, 0.05, z0, t, 0.06, h)
    for zz in (z0, z0 + h - t):
        wbox(frame, u, 0.05, zz, w, 0.06, t)
    for i in range(1, bars[0] + 1):
        wbox(frame, u - w / 2 + w * i / (bars[0] + 1), 0.045, z0, 0.04, 0.04, h)
    for i in range(1, bars[1] + 1):
        wbox(frame, u, 0.045, z0 + h * i / (bars[1] + 1) - 0.025, w, 0.04, 0.05)
    if sill:
        wbox(sill, u, 0.1, z0 - 0.12, w + 0.3, 0.2, 0.12)
    if key:
        wbox(STONE, u, 0.1, z0 + h - 0.05, 0.42, 0.2, 0.6)


def slab(key, y0, y1, pts):
    """A flat plate in the x-z plane from y0 to y1 on outline pts [(x, z)]."""
    v = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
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


def half_disc(key, cx, zc, r, y0, y1, segs=10):
    return slab(key, y0, y1, [(cx + r * math.cos(math.pi * i / segs), zc + r * math.sin(math.pi * i / segs))
                              for i in range(segs + 1)])


def at_d(p, q, d):
    t = (d - p[1]) / (q[1] - p[1])
    return (p[0] + t * (q[0] - p[0]), d)


def build():
    reset()
    W = LF[1][0]                   # half the frontage (6.27)
    DF = 5.0                       # depth of the front block
    CORN, CTOP, PR = 9.4, 9.85, 2.6
    R5, L5 = at_d(LF[1], LF[2], DF), at_d(LF[9], LF[0], DF)

    # ---------------------------------------------------------------- masses on the mapped outline
    prism(BRICK, [LF[0], LF[1], R5, L5], -0.6, CTOP)
    # the west flank is painted white where it stands over the low restaurant
    prism("ch_render", [(LF[0][0] - 0.07, 0.35), (LF[0][0] + 0.2, 0.35), (L5[0] + 0.2, L5[1]), (L5[0] - 0.07, L5[1])], -0.6, CTOP - 0.02)
    rear = [R5] + LF[2:] + [L5]
    prism(BACK, rear, -0.6, 7.0)
    prism(LEAD, rear, 7.0, 7.08)                                  # flat lead roof over the back
    # slate gable roof over the main hall (inside the outline), its back gable in brick
    RA0, RA1, RD1 = -4.5, 6.6, 22.3
    gable_roof(SLATE, RA0, RA1, DF, RD1, 7.0, 2.3, over=0.1, xover=0.0, axis="y")
    gable_end(BACK, RD1 - 0.15, RA0, RA1, 7.0, 2.3, t=0.3, axis="y")
    for u in (-2.0, 1.0, 4.0):                                   # hall windows on the back gable
        box(GLASS, u, RD1 + 0.02, 4.0, 1.1, 0.04, 2.2)
        box(WHITE, u, RD1 + 0.05, 3.9, 1.3, 0.04, 0.1)
    # front block: slate roof running back from the pediment, brick back gable over the hall roof
    gable_roof(SLATE, -W, W, 0.0, DF, CTOP, PR, over=0.3, xover=0.0, axis="y")
    gable_end(BACK, DF - 0.15, -W, W, CTOP, PR - 0.05, t=0.3, axis="y")

    # ---------------------------------------------------------------- the front
    wbox(STONE, 0, 0.07, -0.6, 2 * W + 0.1, 0.14, 1.1)            # plinth
    wbox(STONE, 0, 0.08, 4.4, 2 * W, 0.16, 0.25)                  # band between the floors
    for e in (-1, 1):                                            # rusticated quoins
        for r in range(13):
            wide = 0.9 if r % 2 == 0 else 0.6
            wbox(QUOIN, e * (W - wide / 2 + 0.02), 0.04, 0.5 + r * 0.68, wide, 0.1, 0.62)
            box(QUOIN, e * (W - 0.02), 0.25, 0.5 + r * 0.68, 0.1, 0.5 if r % 2 == 0 else 0.3, 0.62)   # return

    # central doorway: panelled doors, fanlight, stone arch with keystone, pilasters, entablature, swan neck
    DW, SP = 1.9, 2.7
    R = DW / 2
    wbox(DOORC, 0, 0.03, 0.0, DW, 0.06, SP)
    wbox(DARK, 0, 0.065, 0.0, 0.04, 0.02, SP)
    for e in (-1, 1):
        for z0, h in ((0.25, 1.0), (1.45, 1.05)):
            wbox(WHITE, e * R / 2, 0.075, z0, R - 0.3, 0.03, 0.06)
            wbox(WHITE, e * R / 2, 0.075, z0 + h, R - 0.3, 0.03, 0.06)
            wbox(WHITE, e * 0.17, 0.075, z0, 0.06, 0.03, h)
            wbox(WHITE, e * (R - 0.17), 0.075, z0, 0.06, 0.03, h)
    half_disc(GLASS, 0, SP, R, -0.04, 0.0, 12)
    wbox(WHITE, 0, 0.06, SP - 0.08, DW, 0.06, 0.12)
    for i in range(1, 6):
        a = math.pi * i / 6
        beam(WHITE, (0, -0.05, SP), (R * math.cos(a), -0.05, SP + R * math.sin(a)), 0.04, 0.04)
    beam(WHITE, (0, -0.05, SP), (0, -0.05, SP + 0.01), 0.3, 0.3)
    arch(STONE, 0, 0.0, SP, R, R + 0.3, 0.2, segs=10)
    wbox(STONE, 0, 0.15, SP + R - 0.05, 0.45, 0.2, 0.6)           # keystone
    for e in (-1, 1):
        wbox(STONE, e * (R + 0.15), 0.1, 0.0, 0.3, 0.2, SP)       # reveals
        wbox(STONE, e * 1.55, 0.17, 0.0, 0.46, 0.34, 3.6)         # Doric pilasters
        wbox(STONE, e * 1.55, 0.22, 3.45, 0.62, 0.44, 0.18)       # capitals
        wbox(STONE, e * 1.55, 0.22, 0.0, 0.62, 0.44, 0.3)         # bases
    wbox(STONE, 0, 0.22, 3.63, 3.75, 0.44, 0.5)                   # entablature
    wbox(WHITE, 0, 0.3, 4.13, 3.95, 0.6, 0.12)
    # a round-headed hood, open in the middle, each half ending in a scroll
    slab(STONE, -0.16, 0.0, [(-1.8, 4.25), (1.8, 4.25)] + [(1.8 * math.cos(math.pi * i / 14), 4.25 + 0.95 * math.sin(math.pi * i / 14)) for i in range(1, 14)])
    for e in (-1, 1):
        q = [(e * 1.9 * math.cos(math.pi / 2 * i / 7 * 0.86), 4.25 + 1.02 * math.sin(math.pi / 2 * i / 7 * 0.86)) for i in range(8)]
        for (xa, za), (xb, zb_) in zip(q, q[1:]):
            beam(STONE, (xa, -0.3, za), (xb, -0.3, zb_), 0.62, 0.17)
            beam(WHITE, (xa, -0.33, za + 0.1), (xb, -0.33, zb_ + 0.1), 0.72, 0.07)
        beam(STONE, (e * 0.46, 0.0, 5.12), (e * 0.46, -0.66, 5.12), 0.25, verts=12)
        beam(WHITE, (e * 0.46, -0.66, 5.12), (e * 0.46, -0.7, 5.12), 0.12, verts=10)
        beam(STONE, (e * 1.86, 0.0, 4.36), (e * 1.86, -0.6, 4.36), 0.16, verts=10)
    wbox(STONE, 0, 0.2, 4.25, 0.35, 0.3, 1.2)                     # central console
    beam(WHITE, (0, 0.0, 5.75), (0, -0.2, 5.75), 0.48, verts=16)  # oval medallion / tablet
    beam(STONE, (0, -0.2, 5.75), (0, -0.25, 5.75), 0.36, verts=16)
    wbox(STONE, 0, 0.12, 6.25, 0.5, 0.18, 0.35)                   # leaf over it

    # ground floor: a round-headed window either side
    for e in (-1, 1):
        u = e * 4.0
        w, z0, h = 1.15, 0.85, 2.15
        win(u, z0, w, h, bars=(1, 2))
        half_disc(GLASS, u, z0 + h, w / 2, -0.03, 0.0, 8)
        arch(WHITE, u, -0.02, z0 + h, w / 2 - 0.08, w / 2, 0.06, segs=8)
        arch(STONE, u, 0.0, z0 + h, w / 2, w / 2 + 0.22, 0.12, segs=8)
        wbox(STONE, u, 0.1, z0 + h + w / 2 - 0.05, 0.32, 0.18, 0.4)
    # first floor: four tall sashes with keystones
    for u in (-4.35, -1.75, 1.75, 4.35):
        win(u, 5.0, 1.2, 3.4, bars=(2, 3), key=True)

    # cornice with modillions, pediment with raking cornices and an oculus
    wbox(WHITE, 0, 0.27, CORN, 2 * W + 0.6, 0.74, CTOP - CORN)
    wbox(WHITE, 0, 0.12, CORN - 0.15, 2 * W + 0.2, 0.24, 0.15)
    for i in range(21):
        wbox(WHITE, (i - 10) * 0.6, 0.3, CORN - 0.2, 0.18, 0.4, 0.2)
    gable_end(BRICK, 0.15, -W, W, CTOP, PR - 0.05, t=0.3, axis="y")
    k = PR / W
    for e in (-1, 1):
        x0 = e * (W + 0.35)
        beam(WHITE, (x0, -0.3, CTOP + 0.12 - 0.35 * k), (0, -0.3, CTOP + PR + 0.12), 0.75, 0.36)
    zo = CTOP + 0.95
    beam(WHITE, (0, 0.0, zo), (0, -0.12, zo), 0.55, verts=16)
    beam(GLASS, (0, -0.12, zo), (0, -0.14, zo), 0.4, verts=16)
    for a in (0.0, math.pi / 2):
        beam(WHITE, (-0.4 * math.cos(a), -0.15, zo - 0.4 * math.sin(a)),
             (0.4 * math.cos(a), -0.15, zo + 0.4 * math.sin(a)), 0.03, 0.04)

    # cupola behind the pediment: lead-clad base, white lantern with a bell, lead dome, ball and vane
    cd = 2.6
    zb = CTOP + PR - 0.9
    box(LEAD, 0, cd, zb, 1.7, 1.7, 1.45)
    zl = zb + 1.45
    box(WHITE, 0, cd, zl, 2.0, 2.0, 0.18)
    box(DARK, 0, cd, zl + 0.18, 1.2, 1.2, 1.4)
    for ex in (-1, 1):
        for ey in (-1, 1):
            box(WHITE, ex * 0.78, cd + ey * 0.78, zl + 0.18, 0.34, 0.34, 1.4)
        box(WHITE, ex * 0.8, cd, zl + 1.28, 0.16, 1.4, 0.3)
        box(WHITE, 0, cd + ex * 0.8, zl + 1.28, 1.4, 0.16, 0.3)
    cyl("#7a6440", 0, cd, zl + 0.75, 0.55, 0.32, 10, 0.14)         # the bell
    zt = zl + 1.58
    box(WHITE, 0, cd, zt, 2.05, 2.05, 0.2)
    cyl(LEAD, 0, cd, zt + 0.2, 0.3, 0.95, 12, 0.9)
    cyl(LEAD, 0, cd, zt + 0.5, 0.35, 0.9, 12, 0.65)
    cyl(LEAD, 0, cd, zt + 0.85, 0.3, 0.65, 12, 0.22)
    cyl(GOLD, 0, cd, zt + 1.15, 0.22, 0.14, 8, 0.05)
    cyl(IRON, 0, cd, zt + 1.37, 1.2, 0.03, 6)
    beam(IRON, (-0.35, cd, zt + 2.0), (0.35, cd, zt + 2.0), 0.03)
    beam(IRON, (0, cd - 0.35, zt + 2.0), (0, cd + 0.35, zt + 2.0), 0.03)
    box(GOLD, 0.05, cd, zt + 2.3, 1.1, 0.03, 0.06)                 # arrow
    box(GOLD, 0.45, cd, zt + 2.2, 0.25, 0.03, 0.26)                # tail
    cyl(GOLD, -0.5, cd, zt + 2.27, 0.12, 0.08, 4, 0.0)

    # the clock: two white dials facing up and down the street in an oval white and gilt case with a scrolled crest,
    # held out over the pavement on a long white bracket (street pictures 09 and 10)
    D, Z, RD = -2.75, 9.35, 0.86
    CASE = "#f0ede2"

    def oval(key, ry, rz, x0, x1, n=24):
        v = []
        for x in (x0, x1):
            v += [(x, D + ry * math.cos(2 * math.pi * i / n), Z + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]
        f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        ob = poly(key, v, f)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()

    oval(CASE, RD + 0.16, RD + 0.26, -0.24, 0.24)
    oval(GOLD, RD + 0.07, RD + 0.13, -0.26, 0.26)
    oval(DIAL, RD, RD + 0.02, -0.28, 0.28)
    for s in (-1, 1):
        for hr in range(12):
            a = 2 * math.pi * hr / 12
            c, sn = math.cos(a), math.sin(a)
            beam(IRON, (s * 0.285, D + sn * (RD - 0.24), Z + c * (RD - 0.24)), (s * 0.285, D + sn * (RD - 0.07), Z + c * (RD - 0.07)), 0.02, 0.06)
        beam(GOLD, (s * 0.295, D, Z), (s * 0.295, D + s * 0.12, Z + 0.62), 0.02, 0.055)      # minute hand
        beam(GOLD, (s * 0.295, D, Z), (s * 0.295, D + s * 0.2, Z + 0.36), 0.02, 0.09)        # hour hand
        beam(GOLD, (s * 0.28, D, Z), (s * 0.31, D, Z), 0.07, verts=8)
    for k, w, h in ((0, 0.62, 0.16), (1, 0.42, 0.16), (2, 0.2, 0.2)):         # crest
        box(CASE, 0, D, Z + RD + 0.22 + k * 0.15, 0.3, w, h)
    for e in (-1, 1):
        beam(GOLD, (-0.17, D + e * 0.36, Z + RD + 0.26), (0.17, D + e * 0.36, Z + RD + 0.26), 0.13, verts=10)
        beam(GOLD, (-0.17, D + e * 0.2, Z + RD + 0.46), (0.17, D + e * 0.2, Z + RD + 0.46), 0.09, verts=8)
        beam(GOLD, (-0.17, D + e * 0.34, Z - RD - 0.16), (0.17, D + e * 0.34, Z - RD - 0.16), 0.11, verts=8)
    cyl(GOLD, 0, D, Z + RD + 0.7, 0.26, 0.09, 8, 0.02)
    cyl(GOLD, 0, D, Z - RD - 0.5, 0.28, 0.02, 8, 0.13)
    # the bracket: a deep white panelled beam on a carved scroll
    y1 = D + RD + 0.1
    box(CASE, 0, y1 / 2, Z - 0.2, 0.3, -y1, 0.46)
    box(CASE, 0, y1 / 2, Z + 0.26, 0.42, -y1, 0.08)
    box(CASE, 0, y1 / 2, Z - 0.27, 0.4, -y1, 0.07)
    p = lambda t: (0, y1 * 0.72 * t, Z - 1.75 + 1.45 * math.sin(math.pi / 2 * t) ** 0.8)
    for i in range(9):
        beam(CASE, p(i / 9), p((i + 1) / 9), 0.2, 0.2 - 0.006 * i)
    for yy, zz, r in ((-0.22, Z - 0.75, 0.2), (-0.5, Z - 0.45, 0.13)):
        beam(CASE, (-0.12, yy, zz), (0.12, yy, zz), r, verts=10)
        beam(GOLD, (-0.14, yy, zz), (0.14, yy, zz), r * 0.4, verts=8)
    wbox(CASE, 0, 0.06, Z - 1.95, 0.5, 0.12, 2.4)

    # ---------------------------------------------------------------- local (a, d) -> Blender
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
    cv = os.environ.get("CX_CAM")
    if cv:
        ca, cdd, cz = (float(x) for x in cv.split(","))
    else:
        ca, cdd, cz = 0.6, -1.0, 0.3
    cam = dw * cdd + aw * ca
    return finish("corn_exchange", cam=(cam.x, cam.y, cz), lens=50), flip


try:
    info, flip = build()
    lines = [info, "flip=%s" % flip]
    for p, q in zip(FOOT, LF):
        lines.append("  %8.2f %8.2f  a=%6.2f d=%6.2f" % (p[0], p[1], q[0], q[1]))
    with open(LOG, "w") as f:
        f.write("\n".join(lines) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
