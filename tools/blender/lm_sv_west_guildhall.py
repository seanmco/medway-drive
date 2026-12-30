# Rochester Guildhall (1687), now the Guildhall Museum, corrected against a Street View survey of December 2026 (looked at
# only): red brick quoins and window surrounds, many-paned sashes, black feet to the columns, the wing with its bracketed
# eaves, the house on the right with one wide display window, and the rear block in buff-brown brick to the ground with
# its plain chimney gable towards Corporation Street. Started from lm_rochester_guildhall.py, same outline and heights.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_west_guildhall.py   (log: tools/blender/sv_west_guildhall.log)
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, hip_roof, gable_roof, prism, finish, reset
import roch_a_kit as K
importlib.reload(K)

for _k, _v in {"sw_quoin": ("brick_bridge_gemini", 0.55, "#9c4c34"), "sw_wing": ("brick_bridge_gemini", 0.55, "#bb9c82"), "sw_tower": ("brick_bridge_gemini", 0.55, "#85533f"),
               "sw_rear": ("stock_brick_gemini", 0.78, "#8b6a52"), "sw_skirt": ("stock_brick_gemini", 0.78, "#a28a68"),
               "sw_next": ("Bricks097", 0.6, "#6d4836"), "sw_guild": ("Bricks097", 0.6, "#66483a")}.items():
    kit.GAME_TEX[_k] = _v
    kit.TINT_PREVIEW[_k] = _v[2]

LOG = os.path.join(kit.HERE, "sv_west_guildhall.log")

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

BRICK, WING, NEXT, RED = "sw_guild", "sw_wing", "sw_next", "sw_quoin"
LIFT = 1.5        # the street in front stands this much over Y0: the Guildhall and the house on its right are lifted on to it
STONE, WHITE, TILE, SLATE = "ch_ashlar_lt", "#ecebe4", "ch_tile", "ch_slate"
SKY, GOLD, LEAD, DARK, GLASS = "#a9ccc8", "#c9a227", "#4a4f55", "#2b2622", "glass"
CREAM, BLACK = "#e9e1cd", "#1b1c1e"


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


def pane(key, face, P, u, off, z0, su, so, sz):
    """wbox() without the sides nobody can see: only the outward face."""
    ob = wbox(key, face, P, u, off, z0, su, so, sz)
    n = {"-y": (0, -1, 0), "+y": (0, 1, 0), "-x": (-1, 0, 0), "+x": (1, 0, 0)}[face]
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.dot(Vector(n)) < 0.5], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def win(face, P, u, z0, w, h, bars=(1, 2), frame=WHITE, sill=STONE, head=None, key=False):
    pane(GLASS, face, P, u, 0.015, z0, w, 0.03, h)
    t = 0.08
    for du in (-w / 2 + t / 2, w / 2 - t / 2):
        wbox(frame, face, P, u + du, 0.05, z0, t, 0.06, h)
    for zz in (z0, z0 + h - t):
        wbox(frame, face, P, u, 0.05, zz, w, 0.06, t)
    for i in range(1, bars[0] + 1):
        pane(frame, face, P, u - w / 2 + w * i / (bars[0] + 1), 0.045, z0, 0.04, 0.04, h)
    for i in range(1, bars[1] + 1):
        pane(frame, face, P, u, 0.045, z0 + h * i / (bars[1] + 1) - 0.025, w, 0.04, 0.05)
    if sill:
        wbox(sill, face, P, u, 0.1, z0 - 0.12, w + 0.3, 0.2, 0.12)
    if head:
        wbox(head, face, P, u, 0.06, z0 + h, w + 0.3, 0.12, 0.3)
    if key:
        wbox(WHITE, face, P, u, 0.1, z0 + h - 0.05, 0.4, 0.2, 0.6)


def sheet(key, pts, out):
    """One flat face looking towards `out`."""
    n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[1]))
    if n.dot(Vector(out)) < 0:
        pts = pts[::-1]
    return poly(key, pts, [tuple(range(len(pts)))])


def surround(face, P, u, z0, w, h, key="sw_quoin"):
    """Toothed red brick round a window."""
    n = int(h / 0.6)
    for e in (-1, 1):
        for r in range(n):
            s = 0.34 if r % 2 else 0.2
            pane(key, face, P, u + e * (w / 2 + s / 2), 0.02, z0 + r * h / n, s, 0.04, h / n)
    pane(key, face, P, u, 0.02, z0 + h, w + 0.4, 0.04, 0.32)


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
    ARC, DEEP = 4.5, 8.0          # depth of the open arcade: before the door on the left, and the rest of it
    AD = -3.75         # where the one steps back to the other
    ENT, CORN, CTOP = 4.2, 10.8, 11.3
    # The mapped outline has a 2.1 x 2.5 m notch at the back-left corner (open yard, no other building
    # mapped there). The hipped roof is rectangular, so the walls fill that notch rather than leave the
    # roof corner overhanging open air.
    upper = [(A0, FW), (A1, FW), (A1, 21.03), (-5.43, 20.8), (A0, 20.75)]
    prism(BRICK, upper, ENT, CORN)
    lower = [(A0, ARC), (AD, ARC), (AD, DEEP), (A1, DEEP), (A1, 21.03), (-5.43, 20.8), (A0, 20.75)]
    prism(BRICK, lower, -0.6 - LIFT, ENT)
    # arcade: paving, soffit, back wall door and windows, columns, entablature
    box("ch_paving", 0, DEEP / 2, -0.6 - LIFT, A1 - A0, DEEP, 0.62 + LIFT)
    box(WHITE, 0, (DEEP + 0.9) / 2, ENT - 0.12, A1 - A0, DEEP - 0.9, 0.12)
    PALE = "#ddd8ca"                                                      # plain pale walls at the back and the ends, no windows
    pane(PALE, "-y", DEEP, (AD + A1) / 2, 0.03, 0.0, A1 - AD, 0.06, ENT - 0.12)
    pane(PALE, "-x", A1, DEEP / 2, 0.03, 0.0, DEEP, 0.06, ENT - 0.12)
    pane(PALE, "+x", A0, ARC / 2, 0.03, 0.0, ARC, 0.06, ENT - 0.12)
    pane(PALE, "+x", AD, (ARC + DEEP) / 2, 0.03, 0.0, DEEP - ARC, 0.06, ENT - 0.12)
    for u0, u1, d in ((AD, A1, DEEP), (A0, AD, ARC)):
        pane(BLACK, "-y", d, (u0 + u1) / 2, 0.07, 0.0, u1 - u0, 0.02, 0.3)
    pane(RED, "-y", ARC, -5.5, 0.03, 0.0, 3.5, 0.06, ENT - 0.12)          # red brick with a round-headed glazed door
    wbox(BLACK, "-y", ARC, -5.5, 0.08, 0.0, 1.5, 0.08, 2.3)
    for e in (-1, 1):
        pane(GLASS, "-y", ARC, -5.5 + e * 0.35, 0.14, 0.5, 0.55, 0.03, 1.7)
    kit.arch("#b06a48", -5.5, ARC - 0.02, 2.3, 0.76, 1.0, 0.12, 8)
    sheet(GLASS, [(-5.5 + 0.76 * math.cos(math.pi * k / 8), ARC - 0.09, 2.3 + 0.76 * math.sin(math.pi * k / 8)) for k in range(9)], (0, -1, 0))
    for k in (1, 2, 3):
        a = math.pi * k / 4
        beam(WHITE, (-5.5, ARC - 0.12, 2.3), (-5.5 + 0.74 * math.cos(a), ARC - 0.12, 2.3 + 0.74 * math.sin(a)), 0.03)
    box("#b98f35", -5.5, 3.4, 2.75, 0.26, 0.26, 0.45)                     # brass lantern
    for u in (-3.7, 0.0, 3.7):                                            # black ceiling beams
        box(BLACK, u, ((ARC if u < 0 else DEEP) + 0.9) / 2, ENT - 0.4, 0.22, (ARC if u < 0 else DEEP) - 0.9, 0.28)
    for d in (2.6, 5.2):
        box(BLACK, 0, d, ENT - 0.34, A1 - A0, 0.18, 0.22) if d < ARC else box(BLACK, (AD + A1) / 2, d, ENT - 0.34, A1 - AD, 0.18, 0.22)
    box(WHITE, 0, 0.45, ENT - 0.34, A1 - A0 + 0.2, 0.95, 0.7)            # entablature over the columns
    box(WHITE, 0, 0.35, ENT + 0.36, A1 - A0 + 0.3, 0.6, 0.2)             # its cornice / stone band
    # four bays, one under each window: three pairs of columns between square end piers, single ones behind them
    for row, us in ((0.45, (-4.09, -3.41, -0.34, 0.34, 3.41, 4.09)), (4.0, (0.0, 3.75))):
        for u in us:
            box(BLACK, u, row, 0.0, 0.54, 0.54, 0.24)
            box(WHITE, u, row, 0.24, 0.5, 0.5, 0.12)
            cyl(WHITE, u, row, 0.36, ENT - 0.34 - 0.36 - 0.16, 0.22, 12, 0.18)
            box(WHITE, u, row, ENT - 0.34 - 0.16, 0.5, 0.5, 0.16)
    for e in (-1, 1):
        box(BLACK, e * 7.13, 0.45, 0.0, 0.62, 0.62, 0.24)
        box(WHITE, e * 7.13, 0.45, 0.24, 0.52, 0.52, ENT - 0.34 - 0.24)
        box(WHITE, e * 7.13, 0.45, ENT - 0.34 - 0.16, 0.62, 0.62, 0.16)
        # small dark flat-topped dormers either side of the pediment
        box("#2f3336", e * 5.75, 1.75, CTOP + 0.3, 1.5, 2.6, 1.4)
        win("-y", 0.45, e * 5.75, CTOP + 0.55, 1.05, 0.95, bars=(2, 1), sill=None)
        box("#22262a", e * 5.75, 1.7, CTOP + 1.7, 1.75, 2.85, 0.12)
    # first floor front: rusticated stone quoins, four tall sashes with keystones and aprons, cartouche
    for e in (-1, 1):
        for r in range(9):
            wide = 0.75 if r % 2 == 0 else 0.5
            wbox(RED, "-y", FW, e * (A1 - wide / 2), 0.04, ENT + 0.56 + r * 0.67, wide, 0.1, 0.62)
        for u in (2.2, 5.3):
            win("-y", FW, e * u, 5.5, 1.5, 3.5, bars=(3, 5), sill=BLACK, key=True)
            surround("-y", FW, e * u, 5.5, 1.5, 3.5)
            wbox(RED, "-y", FW, e * u, 0.06, 4.75, 1.3, 0.1, 0.5)          # apron
    wbox(WHITE, "-y", FW, 0, 0.08, 6.2, 0.95, 0.16, 1.1)                  # two carved white tablets
    wbox(CREAM, "-y", FW, 0, 0.17, 6.4, 0.65, 0.03, 0.7)
    wbox(WHITE, "-y", FW, 0, 0.1, 7.3, 1.15, 0.24, 0.14)
    wbox(WHITE, "-y", FW, 0, 0.1, 6.02, 0.5, 0.2, 0.18)
    wbox(WHITE, "-y", FW, 0, 0.08, 8.0, 0.8, 0.16, 1.1)
    wbox(CREAM, "-y", FW, 0, 0.17, 8.2, 0.52, 0.03, 0.65)
    wbox(WHITE, "-y", FW, 0, 0.1, 9.1, 0.95, 0.22, 0.12)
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
    wbox(GOLD, "-y", FW - 0.1, 0, 0.12, cz + 0.35, 0.8, 0.06, 0.9)        # gilded shield, red in the middle
    wbox("#9c3328", "-y", FW - 0.1, 0, 0.16, cz + 0.5, 0.45, 0.04, 0.55)
    wbox(GOLD, "-y", FW - 0.1, 0, 0.14, cz + 1.3, 0.45, 0.06, 0.25)
    for e in (-1, 1):
        wbox(WHITE, "-y", FW - 0.1, e * 0.85, 0.1, cz + 0.2, 0.3, 0.08, 0.9)
    # side dormers on the hipped roof (right side shows above the low annex; both for symmetry)
    for e in (-1, 1):
        for d in (8.0, 12.5, 16.5):
            xf = e * 6.9
            xb = e * 4.4
            box("#33373a", (xf + xb) / 2, d, 11.3, abs(xf - xb), 1.4, 1.4)
            win("+x" if e > 0 else "-x", xf, d, 11.68, 0.8, 0.8, bars=(1, 1), sill=None)
            gable_roof(TILE, min(xf, xb), max(xf, xb), d - 0.7, d + 0.7, 12.7, 0.45, over=0.12, xover=0.1)
    # cupola: lead base, white lantern posts, lead dome, gilded ball and the ship vane
    cd = 4.25
    # the cross roof it stands on: ridge along the front, brick gables with white copings at both ends
    gable_roof(TILE, A0 + 0.2, A1 - 0.2, FW, 8.25, CTOP, 4.0, over=0.1, xover=0.0)
    for e in (-1, 1):
        kit.gable_end(BRICK, e * (A1 - 0.15), FW, 8.25, CTOP, 4.15, t=0.3)
        for y0 in (FW - 0.1, 8.35):
            beam(WHITE, (e * (A1 - 0.15), y0, CTOP + 0.05), (e * (A1 - 0.15), 4.25, CTOP + 4.25), 0.42, 0.18)
    top = [o for o in bpy.context.scene.objects]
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
    for ob in bpy.context.scene.objects:                                   # the whole cupola stands on that ridge
        if ob not in top:
            for v in ob.data.vertices:
                v.co.z -= 1.0
    # back wall: red brick, tall round-headed windows with round ones over them; right side above the annex
    for u in (-4.6, -1.6, 1.6, 4.6):
        P = 20.8 + (u + 5.43) / 12.89 * 0.23 + 0.01
        win("+y", P, u, 5.0, 1.2, 2.5, bars=(3, 4), sill=BLACK)
        sheet(GLASS, [(u - 0.6 * math.cos(math.pi * k / 8), P + 0.03, 7.5 + 0.6 * math.sin(math.pi * k / 8)) for k in range(9)], (0, 1, 0))
        for q in range(8):
            a0, a1 = math.pi * q / 8, math.pi * (q + 1) / 8
            beam(RED, (u + 0.72 * math.cos(a0), P + 0.03, 7.5 + 0.72 * math.sin(a0)), (u + 0.72 * math.cos(a1), P + 0.03, 7.5 + 0.72 * math.sin(a1)), 0.24, 0.08)
        ring = [(u - 0.45 * math.cos(math.tau * k / 12), P + 0.03, 9.3 + 0.45 * math.sin(math.tau * k / 12)) for k in range(12)]
        sheet(GLASS, ring, (0, 1, 0))
        for k in range(12):
            beam(WHITE, ring[k], ring[(k + 1) % 12], 0.09, 0.06)
        wbox(WHITE, "+y", P, u, 0.05, 9.27, 0.9, 0.05, 0.05)
        wbox(WHITE, "+y", P, u, 0.05, 8.87, 0.05, 0.05, 0.86)
    for d in (12.5, 16.5):
        win("+x", A1, d, 6.6, 1.3, 2.9, bars=(2, 3), key=True)
    # low rear annex on the right (flat lead roof)
    ann = [(A1, 10.58), (8.17, 10.58), (8.08, 19.77), (11.36, 19.83), (11.35, 21.22), (A1, 21.03)]
    prism(BRICK, ann, -0.6 - LIFT, 6.0)
    prism(LEAD, ann, 6.0, 6.25)
    for ob in bpy.context.scene.objects:
        for v in ob.data.vertices:
            v.co.z += LIFT

    # ---------------------------------------------------------------- left wing, High Street part
    W0, W1, WF, WE, WS = -14.15, A0, -3.75, 10.2, 9.5
    side = lambda d: W0 - 0.45 * (d - WF) / 25.5                             # the slanted yard wall
    wing = [(W0, WF), (-7.79, -3.74), (W1, 0.0), (W1, WS), (side(WS), WS)]
    prism(WING, wing, -0.6, WE)
    box(CREAM, (W0 + W1) / 2, (WF + WS) / 2, WE, W1 - W0 + 1.1, WS - WF + 1.1, 0.2)
    box(BLACK, (W0 + W1) / 2, (WF + WS) / 2, WE + 0.2, W1 - W0 + 1.25, WS - WF + 1.25, 0.14)            # gutter
    box(CREAM, (W0 + W1) / 2, (WF + WS) / 2, WE - 0.45, W1 - W0 + 0.12, WS - WF + 0.12, 0.45)
    for i in range(14):                                                    # brackets under the deep eaves
        box(CREAM, W0 + 0.2 + i * 0.48, WF - 0.28, WE - 0.22, 0.17, 0.5, 0.22)
        box(CREAM, W0 - 0.28, WF + 0.2 + i * 0.48, WE - 0.22, 0.5, 0.17, 0.22)
    for i in range(7):
        box(CREAM, -7.79 + 0.28, WF + 0.2 + i * 0.5, WE - 0.22, 0.5, 0.17, 0.22)
    box(RED, (W0 + W1) / 2, (WF + 0.0) / 2, 4.95, W1 - W0 + 0.12, 0.0 - WF + 0.12, 0.25)   # string course
    box(RED, W0 - 0.05, (WF + WS) / 2, 4.95, 0.35, WS - WF, 0.25)
    hip_roof(TILE, W0 - 0.2, W1, WF, WS + 3.0, WE + 0.35, 3.1, over=0.55)
    for e, x in ((-1, W0), (1, -7.79)):
        for r in range(14):
            wide = 0.7 if r % 2 == 0 else 0.45
            wbox(RED, "-y", WF, x - e * wide / 2, 0.03, r * 0.7, wide, 0.08, 0.6)
            wbox(RED, "-x" if e < 0 else "+x", W0 if e < 0 else -7.79, WF + wide / 2, 0.03, r * 0.7, wide, 0.08, 0.6)
    for u in (-12.5, -9.6):
        win("-y", WF, u, 2.3, 1.2, 2.3, bars=(2, 3), sill=BLACK)
        wbox(RED, "-y", WF, u, 0.03, 4.6, 1.5, 0.06, 0.3)
        c0, c1 = ("#2b4a9a", "#d8b43c") if u < -11 else ("#b8322e", "#4d8fa8")   # plain coloured display boards inside
        wbox(c0, "-y", WF, u, 0.055, 2.4, 1.02, 0.05, 1.2)
        for q in range(3):
            for r in range(2):
                wbox((c1, "#e6dcc0", c0)[(q + r) % 3], "-y", WF, u - 0.35 + q * 0.35, 0.03, 3.65 + r * 0.42, 0.3, 0.035, 0.38)
        win("-y", WF, u, 6.2, 1.2, 2.6, bars=(2, 3), sill=BLACK)
        wbox(RED, "-y", WF, u, 0.03, 8.8, 1.5, 0.06, 0.3)
    for d in (0.5, 4.4):
        win("-x", side(d), d, 2.3, 1.05, 2.2, bars=(2, 3), sill=BLACK)
        win("-x", side(d), d, 6.2, 1.05, 2.6, bars=(2, 3), sill=BLACK)
    # round-topped green and gold notice board on the forecourt side, and the hanging sign
    wbox("#b08a3a", "+x", -7.72, -1.95, 0.05, 2.7, 0.95, 0.1, 1.75)
    wbox("#24452f", "+x", -7.72, -1.95, 0.08, 2.76, 0.83, 0.1, 1.63)
    sheet("#24452f", [(-7.58, -1.95 - 0.47 * math.cos(math.pi * k / 8), 4.4 + 0.47 * math.sin(math.pi * k / 8)) for k in range(9)], (1, 0, 0))
    for z in (3.1, 3.4, 3.7, 4.0):
        wbox("#c9a75a", "+x", -7.72, -1.95, 0.14, z, 0.5, 0.01, 0.06)
    box(BLACK, -10.0, WF - 0.6, 7.75, 0.05, 1.2, 0.05)
    box("#b08a3a", -10.0, WF - 0.65, 6.4, 0.07, 0.95, 1.25)
    box("#24452f", -10.0, WF - 0.65, 6.46, 0.09, 0.83, 1.13)
    for z in (6.75, 7.0, 7.25):
        box("#c9a75a", -10.0, WF - 0.65, z, 0.1, 0.5, 0.06)
    # dormer on the front hip and a chimney stack
    dc = (W0 + W1) / 2
    box("#33363a", dc, -2.4, WE + 0.2, 1.5, 2.4, 1.7)
    win("-y", -3.6, dc, WE + 0.6, 1.05, 1.1, bars=(2, 2), sill=None)
    box("#1f2123", dc, -2.45, WE + 1.9, 1.95, 2.9, 0.14)
    box(WING, -8.6, 3.0, WE, 1.1, 0.9, 4.0)
    box(WING, -8.6, 3.0, WE + 4.0, 1.3, 1.1, 0.18)
    for k in (-0.25, 0.25):
        cyl("#a85c3e", -8.6 + k, 3.0, WE + 4.18, 0.5, 0.12, 8)

    # ------------------------------------------------- the mansard block towards Corporation Street, and the tower
    K.M.clear()
    BB, ROOF, UP, EA = "sw_rear", "ra_mansard", "ra_tile", 12.0
    yard = K.Wall([(-14.6, 21.74), (side(WS), WS)], blender=True)            # u runs from the Corporation Street corner
    end = K.Wall([(-8.30, 22.23), (-14.6, 21.74)], blender=True)
    inner = K.Wall([(W1, 18.3), (-8.11, 18.19), (-8.30, 22.23)], blender=True)
    EM = end.L / 2
    # street side: a large and a narrow sash on both floors; end wall: blank below, two sashes, then one in the gable
    low = [K.op(3.0, 1.5, 3.9, 6.5), K.op(6.7, 0.95, 4.3, 6.3)]
    up = [K.op(3.0, 1.45, 8.5, 11.0, lit=1), K.op(6.7, 0.95, 8.9, 10.9, lit=1)]
    e1, e2 = [K.op(1.85, 1.3, 3.8, 6.7), K.op(4.05, 1.3, 3.8, 6.7, lit=1)], [K.op(2.65, 1.2, 8.75, 11.1)]
    K.row(yard, BB, 0, yard.L, -1.2, 7.4, low)
    K.row(yard, BB, 0, yard.L, 7.4, EA, up)
    K.row(end, BB, 0, end.L, -1.2, 8.2, e1)
    K.row(end, BB, 0, end.L, 8.2, EA, e2)
    for w, ops in ((yard, low + up), (end, e1 + e2)):
        for o in ops:
            K.glaze(w, o, bars=(2 if o["w"] < 1.1 else 3, 5), sill=WHITE, fw=0.09)
            K.bx(w, RED, o["u"] - o["w"] / 2 - 0.12, o["u"] + o["w"] / 2 + 0.12, o["z1"], o["z1"] + 0.3, 0.14, 0.165)      # flat red heads
    K.bx(yard, RED, 0, yard.L, 7.35, 7.5, 0.14, 0.19)                        # one thin red band
    K.bx(end, RED, 0, end.L, 8.1, 8.25, 0.14, 0.19)
    K.bx(end, "sw_skirt", -0.1, end.L + 0.1, -1.2, 1.9, 0.14, 0.28)
    K.bx(yard, "sw_skirt", -0.1, yard.L, -1.2, 1.2, 0.14, 0.22)
    K.bx(yard, "#1d2422", 0.5, 1.9, 4.2, 5.5, 0.14, 0.22)                    # dark notice board
    K.bx(yard, "#8d8a6c", 0.62, 1.78, 4.32, 5.38, 0.22, 0.225)
    K.bx(yard, "#1d2422", 0.7, 1.7, 4.4, 5.3, 0.225, 0.23)
    for a, b in ((-0.5, yard.L + 0.3),):                                     # cornice on the street side, short return on the end
        K.bx(yard, WHITE, a, b, EA - 0.3, EA, 0.0, 0.5)
        K.bx(yard, WHITE, a + 0.2, b, EA - 0.55, EA - 0.3, 0.0, 0.3)
    K.bx(end, WHITE, end.L - 0.6, end.L + 0.4, EA - 0.3, EA, 0.0, 0.4)
    for i in range(int(yard.L / 0.6)):
        K.bx(yard, WHITE, 0.3 + i * 0.6 - 0.07, 0.3 + i * 0.6 + 0.07, EA - 0.42, EA - 0.3, 0.3, 0.46, top=False)
    # the end wall goes up as a lopsided brick gable: nearly upright on the left, a straight slope up to the chimney left of
    # the middle, a short slope down and then the steep side of the mansard on the right
    K.pg(end, BB, [(-0.05, EA), (end.L + 0.05, EA), (end.L - 0.8, 14.85), (end.L - 2.6, 16.8), (1.7, 16.95), (-0.02, 14.95)], -0.35, 0.14, back=True)
    for p, q in (((-0.1, 14.93), (1.7, 16.95)), ((end.L - 2.6, 16.8), (end.L - 0.78, 14.85)), ((end.L - 0.8, 14.85), (end.L + 0.02, 12.05)), ((1.7, 16.95), (end.L - 2.6, 16.8))):
        K.pg(end, "#3a3632", [p, (p[0], p[1] - 0.14), (q[0], q[1] - 0.14), q], -0.4, 0.2, back=True)
    K.stack(end, BB, 2.35, -0.45, 16.5, 18.9, 1.25, 0.85, pots=2, pot="#4a3a32")
    K.row(inner, BB, 0, inner.L, -1.2, EA, [])
    # round window near the tower
    def disc(w, u, z, r0, r1, key, o0, o1, n=14):
        c = [(math.cos(math.tau * i / n), math.sin(math.tau * i / n)) for i in range(n)]
        if r0 <= 0:
            K.pg(w, key, [(u + x * r1, z + y * r1) for x, y in c], o0, o1, sides=False)
            return
        for i in range(n):
            a, b = c[i], c[(i + 1) % n]
            K.pg(w, key, [(u + a[0] * r0, z + a[1] * r0), (u + a[0] * r1, z + a[1] * r1), (u + b[0] * r1, z + b[1] * r1), (u + b[0] * r0, z + b[1] * r0)], o0, o1)
    disc(yard, 9.45, 9.7, 0, 0.62, GLASS, 0.14, 0.15)
    disc(yard, 9.45, 9.7, 0.55, 0.7, WHITE, 0.14, 0.2)
    disc(yard, 9.45, 9.7, 0.7, 0.95, RED, 0.14, 0.18)
    ring = K.ccw([Vector(p) for p in ((-14.6, 21.74), (-8.25, 22.23), (W1, WS), (side(WS), WS))])
    def slope(i):
        """The outline moved in by i on the long sides only: the roof runs square into the end gable."""
        q = K.inset(ring, i)
        for p in q:
            if p.y > 16:
                p.y += i - 0.06
        return q
    r0, r1, r2 = slope(-0.42), slope(0.75), slope(2.95)
    K.loft(ROOF, r0, EA, r1, 14.6)
    K.loft("#a9adb0", slope(0.7), 14.6, slope(0.8), 14.72)
    K.loft(UP, r1, 14.68, r2, 16.6)
    K.cap(UP, r2, 16.6)
    K.cap(WHITE, r0, EA, down=True)
    for w, us in ((yard, ((3.0, 1.55), (6.7, 1.45), (9.75, 0.95))),):
        for u, wd in us:
            f = 0.02
            K.bx(w, WHITE, u - wd / 2, u + wd / 2, 12.35, 15.75, -2.4, f)
            K.xp(w, "#a9adb0", u - wd / 2 - 0.14, u + wd / 2 + 0.14, [(f + 0.16, 15.75), (f + 0.16, 15.87), (-2.6, 16.1), (-2.6, 15.75)])
            v = K.Wall([Vector(w.P(0, f, 0)[:2]), Vector(w.P(w.L, f, 0)[:2])], blender=True)
            K.pg(w, UP, [(u - wd / 2 - 0.05, 15.87), (u + wd / 2 + 0.05, 15.87), (u, 16.5)], -2.8, f - 0.1)
            K.glaze(v, K.op(u, wd - 0.22, 12.6, 15.6), bars=(2 if wd < 1.2 else 3, 6), fw=0.08, o=0.01)
    for u, o, so in ((4.95, -0.45, 0.9), (8.55, -0.75, 0.9)):
        K.stack(yard, BB, u, o, 12.0, 18.3, 1.0, so, pots=3, pot="#4a3a32")
    K.stack(inner, BB, 0.75, -1.2, 14.0, 18.3, 1.0, 0.9, pots=2, pot="#4a3a32")
    for u in (5.0, 8.4):
        K.bx(yard, "#2a2a2a", u - 0.05, u + 0.05, -0.4, EA - 0.5, 0.14, 0.25, top=False, bottom=False)

    # the clock tower
    TB, TS = "sw_tower", "#cdc6b4"
    ca, cdd, h = -15.85, 9.7, 1.68

    def sq(r):
        """Four walls of a square of half-width r round the tower's centre: yard side, street side, wing, far side."""
        q = [(ca - r, cdd + r), (ca - r, cdd - r), (ca + r, cdd - r), (ca + r, cdd + r)]
        return [K.Wall([q[i], q[(i + 1) % 4]], blender=True) for i in range(4)]
    for w in sq(1.95):
        K.bx(w, TB, 0, w.L, -1.2, 11.2, -0.2, 0.0, ends=False, top=False, bottom=False)
        K.bx(w, TS, -0.12, w.L + 0.12, 10.3, 10.5, 0.0, 0.12)
        K.bx(w, TS, -0.1, w.L + 0.1, 11.2, 11.4, -0.4, 0.1)
        for z in (5.2, 8.7):                                                 # thin pale bands
            K.bx(w, TS, 0, w.L, z, z + 0.2, 0.0, 0.05, bottom=False)
    for w in sq(h - 0.14):
        m = w.L / 2
        o = K.op(m, 0.95, 11.75, 13.25, 0.47, n=8)
        K.row(w, TB, -0.14, w.L + 0.14, 11.0, 17.6, [o])
        K.glaze(w, o, bars=(1, 2), sill=TS)
        hd, hu = K.arc(m - 0.47, m + 0.47, 12.78, 0.47, 8), K.arc(m - 0.8, m + 0.8, 12.78, 0.8, 8)
        for i in range(8):
            K.pg(w, TS, [hd[i], hd[i + 1], hu[i + 1], hu[i]], 0.14, 0.22)
        for e in (-1, 1):
            K.bx(w, TS, m + e * 0.85 - 0.25, m + e * 0.85 + 0.25, 12.6, 12.9, 0.14, 0.22)
            K.bx(w, TB, m + e * (m - 0.12) - 0.26, m + e * (m - 0.12) + 0.26, 11.4, 17.5, 0.14, 0.2)
            K.bx(w, TS, m + e * 0.72 - 0.17, m + e * 0.72 + 0.17, 15.65, 15.95, 0.14, 0.24)
        K.bx(w, TS, m - 0.17, m + 0.17, 16.35, 16.75, 0.14, 0.24)
        K.bx(w, TS, m - 0.2, m + 0.2, 14.6, 15.25, 0.14, 0.24)
        disc(w, m, 15.8, 0, 0.48, GLASS, 0.14, 0.17)
        disc(w, m, 15.8, 0.45, 0.72, TS, 0.14, 0.24)
        K.bx(w, TB, -0.2, w.L + 0.2, 17.35, 17.6, 0.14, 0.26)
        for i in range(9):
            u = (i + 0.5) * w.L / 9
            K.bx(w, TS, u - 0.08, u + 0.08, 17.62, 17.78, 0.1, 0.38, top=False)
        K.bx(w, TS, -0.48, w.L + 0.48, 17.78, 17.98, -0.3, 0.48)
        K.bx(w, TS, -0.2, w.L + 0.2, 17.98, 18.55, -0.1, 0.2, back=True)
        K.bx(w, TS, -0.28, w.L + 0.28, 18.55, 18.68, -0.18, 0.28, back=True)
    # K.cyl works in plan coordinates, which here are (a, d)
    s2 = math.sqrt(2)
    K.cyl("ra_slate", ca, cdd, 18.0, 2.75, 1.2 * s2, 4, 0.7 * s2, turn=math.pi / 4)
    for ea in (-1, 1):
        for ed in (-1, 1):
            for t in (0.0, 0.62):
                x, y = ca + ea * (h - 0.1 - (t if ed > 0 else 0)), cdd + ed * (h - 0.1 - (t if ed < 0 else 0))
                K.cyl(TS, x, y, 18.68, 0.18, 0.07, 6, 0.17, top=False)
                K.cyl(TS, x, y, 18.86, 0.26, 0.17, 6, 0.13)
                K.cyl(TS, x, y, 19.12, 0.16, 0.05, 6, 0.02)
    K.cyl(WHITE, ca, cdd, 20.7, 0.18, 0.92, 8, turn=math.pi / 8)
    K.cyl("#5b6266", ca, cdd, 20.88, 0.95, 0.5, 8, top=False, turn=math.pi / 8)
    for i in range(8):
        a = math.pi / 8 + math.tau * i / 8
        K.cyl(WHITE, ca + math.cos(a) * 0.74, cdd + math.sin(a) * 0.74, 20.88, 0.95, 0.09, 6, top=False)
    K.cyl(WHITE, ca, cdd, 21.72, 0.2, 0.86, 8, 1.0, turn=math.pi / 8)
    dome = "#7f978a"
    K.cyl(dome, ca, cdd, 21.92, 0.1, 1.02, 12, 0.98, top=False)
    K.cyl(dome, ca, cdd, 22.02, 0.32, 0.86, 12, 0.72, top=False)
    K.cyl(dome, ca, cdd, 22.34, 0.24, 0.72, 12, 0.42, top=False)
    K.cyl(dome, ca, cdd, 22.58, 0.14, 0.42, 12, 0.1)
    K.cyl("#4b5552", ca, cdd, 22.7, 1.9, 0.05, 6, 0.015)
    K.flush()

    # ---------------------------------------------------------------- right building on the street line
    before = set(bpy.context.scene.objects)
    rb = [(7.50, -5.11), (11.30, -5.13), (12.43, 10.53), (8.17, 10.58), (A1, 10.58), (A1, 0.0)]
    RT = 10.2
    prism(NEXT, rb, -0.6 - LIFT, RT)
    prism(NEXT, [(7.4, -5.2), (11.4, -5.2), (11.48, -4.2), (7.4, -4.2)], RT - 0.55, RT + 0.45)  # brick parapet
    prism("#8f897b", [(7.36, -5.24), (11.44, -5.24), (11.5, -4.2), (7.36, -4.2)], RT + 0.45, RT + 0.53)
    prism(NEXT, [(7.36, -5.26), (11.44, -5.26), (11.5, -4.2), (7.36, -4.2)], RT - 0.7, RT - 0.55)
    prism("#3e4247", rb, RT, RT + 0.12)
    hip_roof(SLATE, 7.9, 11.4, -4.7, 10.1, RT + 0.12, 1.8, over=0.0)
    # white pilastered shopfront with a plain fascia
    win("-y", -5.16, 9.4, 0.85, 3.1, 2.15, bars=(2, 0), sill=WHITE)         # one display window across the front
    for q, c in enumerate(("#d9a441", "#7d4a9c", "#c8503f")):               # plain coloured boards behind the glass
        wbox(c, "-y", -5.16, 8.4 + q * 1.0, 0.035, 1.05, 0.8, 0.035, 1.75)
        wbox("#ece4d2", "-y", -5.16, 8.4 + q * 1.0, 0.05, 1.7, 0.5, 0.02, 0.5)
    wbox(NEXT, "-y", -5.16, 9.4, 0.05, -0.3, 3.3, 0.1, 1.05)
    for u in (7.68, 11.12):
        wbox(WHITE, "-y", -5.16, u, 0.1, -0.3, 0.26, 0.22, 3.4)
    wbox(WHITE, "-y", -5.16, 9.4, 0.12, 3.1, 3.8, 0.24, 0.55)
    wbox(WHITE, "-y", -5.16, 9.4, 0.2, 3.65, 3.95, 0.42, 0.14)
    for z in (4.4, 7.3):
        for u in (8.45, 10.2):
            win("-y", -5.16, u, z, 0.95, 1.85, bars=(2, 3))
    for d, z, w, h in ((-2.9, 7.6, 0.95, 1.4), (-2.6, 5.0, 1.0, 1.45), (-0.7, 6.9, 0.7, 1.05), (-0.75, 4.6, 0.7, 1.15)):      # small uneven sashes
        win("-x", 7.47, d, z, w, h, bars=(2, 3), sill=WHITE)
    win("-x", 7.47, -3.6, 1.2, 1.2, 1.4, bars=(2, 2), sill=WHITE)
    door("-x", 7.47, -1.5, 0.0, 0.95, 2.3, col="#2f4a3c")
    for ob in bpy.context.scene.objects:
        if ob not in before:
            for v in ob.data.vertices:
                v.co.z += LIFT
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
    cam = (dw * 0.75 - aw * 1.0)
    return finish("sw_guildhall", cam=(cam.x, cam.y, 0.38), lens=50), flip


try:
    info, flip = build()
    # footprint in local (a, d) for checking
    lines = [info, K.far("sw_guildhall", 0.5, 1.1, 10.5), "flip=%s" % flip]
    for p in FOOT:
        q = Vector(p) - C
        lines.append("  %8.2f %8.2f  a=%6.2f d=%6.2f" % (p[0], p[1], q.dot(AH), q.dot(DH)))
    with open(LOG, "w") as f:
        f.write("\n".join(lines) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
