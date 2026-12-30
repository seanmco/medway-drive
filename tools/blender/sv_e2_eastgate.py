# Second version of lm_eastgate_house.py: the street front redone (one long oriel, thin strip of lights under the first
# beam, shallower jetties), brick, tiles and plaster in the keys lm_rochester.gd keeps for the house, paler leaded glass.
# Writes assets/models/se2_eastgate_house.glb; the outline, the collision and the rest of the house are as they were.
# Eastgate House (1590-91), High Street, Rochester: Elizabethan red-brick town house with two jettied,
# timber-framed gabled bays to the High Street, white rendered gables to the north, and on the garden
# (south) side the chimney gable, the octagonal brick stair turret, a three-storey glazed bay, the porch
# with its stone doorway and a second bay. Built on the mapped footprint (OpenStreetMap, data/tiles/t_-2_0)
# and exported as glTF for Godot.
# Run: blender-launcher.exe --background --python tools/blender/sv_e2_eastgate.py
#
# Everything is modelled in the house's own frame (the frame scripts/lm_rochester.gd eastgate_house() used):
#   u = metres along the High Street front, +u to the south (game axis (0.475, 0.88)),
#   v = metres across it, +v out towards the street (game axis (-0.88, 0.475)),
#   h = metres above Y0.
# At the end every vertex is mapped to Blender (x = game x - OX, y = -(game z - OZ), z = h), with
# OX, OZ = the frame centre, so the glTF node placed at (OX, Y0, OZ) in Godot lands on the map.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, cyl, beam, gable_roof, gable_end, hip_roof, finish, reset

LOG = os.path.join(kit.HERE, "sv_e2_eastgate.log")
EXTRA = os.environ.get("EG_EXTRA_VIEWS", "")   # folder for extra check renders (not part of the asset)

OX, OZ, Y0 = -1656.83, 310.94, 5.35
AX = (0.475, 0.88)        # game +u
AY = (-0.88, 0.475)       # game +v

BRICK = "se2_eg_brick"
TILE = "se2_moss"
REND = "eg_plaster"
STONE = "ch_ashlar_lt"
RAG = "ch_rag"
TIM = "#242220"           # black-painted timber
GL = "#3b444b"            # leaded lights, catching the sky
LIT = "se2_lead_lit"      # the same with a room lit behind at night
WASH = "se2_eg_wash"      # the stair tower: old pale wash worn off the brick
TOWER = "se2_eg_tower"
_n = [0]


def pane():
    """Every third window or so has a light behind it after dark."""
    _n[0] += 1
    return LIT if _n[0] % 5 in (1, 3) else GL
POT = "#9a4b2e"
IRON = "#151515"

E = 6.7                   # eaves of the brick ranges (surveyed walls 6.8 m, ridge 11.6 m)


def B(key, u0, u1, v0, v1, h0, h1):
    """Axis-aligned box in the house frame from corner ranges (any order)."""
    return box(key, (u0 + u1) * 0.5, (v0 + v1) * 0.5, min(h0, h1), abs(u1 - u0), abs(v1 - v0), abs(h1 - h0))


def octo(key, cu, cv, R, h0, h1):
    """Octagonal prism, R to the corners, one flat face looking along +u."""
    pts = [(cu + R * math.cos(math.radians(22.5 + 45 * i)), cv + R * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
    return prism(key, pts, h0, h1)


def octo_cap(key, cu, cv, R, h0, rise):
    v = [(cu + R * math.cos(math.radians(22.5 + 45 * i)), cv + R * math.sin(math.radians(22.5 + 45 * i)), h0) for i in range(8)]
    v.append((cu, cv, h0 + rise))
    f = [tuple(range(7, -1, -1))] + [(i, (i + 1) % 8, 8) for i in range(8)]
    return poly(key, v, f)


def lwin_v(uc, vf, s, h0, w, ht):
    """Leaded mullioned window in a black frame on a wall face at v = vf looking along s*v."""
    B(TIM, uc - w / 2, uc + w / 2, vf, vf + s * 0.07, h0, h0 + ht)
    B(pane(), uc - w / 2 + 0.08, uc + w / 2 - 0.08, vf + s * 0.07, vf + s * 0.09, h0 + 0.08, h0 + ht - 0.08)
    n = max(1, int(round(w / 0.52)))
    for i in range(1, n):
        x = uc - w / 2 + w * i / n
        B(TIM, x - 0.035, x + 0.035, vf + s * 0.09, vf + s * 0.12, h0 + 0.08, h0 + ht - 0.08)
    if ht > 1.25:
        z = h0 + ht * 0.55
        B(TIM, uc - w / 2 + 0.08, uc + w / 2 - 0.08, vf + s * 0.09, vf + s * 0.12, z, z + 0.07)


def lwin_u(vc, uf, s, h0, w, ht):
    """The same on a wall face at u = uf looking along s*u."""
    B(TIM, uf, uf + s * 0.07, vc - w / 2, vc + w / 2, h0, h0 + ht)
    B(pane(), uf + s * 0.07, uf + s * 0.09, vc - w / 2 + 0.08, vc + w / 2 - 0.08, h0 + 0.08, h0 + ht - 0.08)
    n = max(1, int(round(w / 0.52)))
    for i in range(1, n):
        y = vc - w / 2 + w * i / n
        B(TIM, uf + s * 0.09, uf + s * 0.12, y - 0.035, y + 0.035, h0 + 0.08, h0 + ht - 0.08)
    if ht > 1.25:
        z = h0 + ht * 0.55
        B(TIM, uf + s * 0.09, uf + s * 0.12, vc - w / 2 + 0.08, vc + w / 2 - 0.08, z, z + 0.07)


def stack(u, v, h0, h1, su=1.2, sv=1.2):
    """Tall brick chimney stack with oversailing courses and a pair of pots."""
    B(BRICK, u - su / 2, u + su / 2, v - sv / 2, v + sv / 2, h0, h1)
    B(BRICK, u - su / 2 - 0.08, u + su / 2 + 0.08, v - sv / 2 - 0.08, v + sv / 2 + 0.08, h1 - 1.0, h1 - 0.84)
    B(BRICK, u - su / 2 - 0.1, u + su / 2 + 0.1, v - sv / 2 - 0.1, v + sv / 2 + 0.1, h1 - 0.25, h1)
    for e in (-0.28, 0.28):
        cyl(POT, u + e * su / 1.2, v, h1, 0.65, 0.18, 8, 0.14)


def barge_u(uf, vc, half, z, rise, over=0.25):
    """Black bargeboards on a gable at u = uf (gable spanning v vc +- half, eaves z)."""
    k = rise / half
    for e in (-1, 1):
        beam(TIM, (uf, vc + e * (half + over), z - over * k - 0.12), (uf, vc, z + rise - 0.1), 0.1, 0.3)


def barge_v(vf, uc, half, z, rise, over=0.25):
    k = rise / half
    for e in (-1, 1):
        beam(TIM, (uc + e * (half + over), vf, z - over * k - 0.12), (uc, vf, z + rise - 0.1), 0.1, 0.3)


A0, A1 = -2.3, 7.05       # the timbered part of the street front


def lights(uc, half, v, h0, h1, n, rows):
    """Leaded lights in a projecting frame: n across, `rows` heights of the transoms."""
    B(pane(), uc - half, uc + half, v, v + 0.02, h0, h1)
    for i in range(n + 1):
        x = uc - half + 2 * half * i / n
        B(TIM, x - 0.04, x + 0.04, v, v + 0.07, h0, h1)
    for z in rows:
        B(TIM, uc - half, uc + half, v, v + 0.06, z - 0.035, z + 0.035)


def oriel(uc, half, wall, out, h0, h1, n, brackets):
    """A projecting window: sill, sides, lights in two rows, moulded head, carved brackets below."""
    f = wall + out
    B(TIM, uc - half - 0.14, uc + half + 0.14, wall - 0.05, f + 0.1, h0 - 0.16, h0)
    B(TIM, uc - half - 0.05, uc + half + 0.05, wall - 0.05, f + 0.04, h0 - 0.24, h0 - 0.16)
    B(TIM, uc - half - 0.04, uc + half + 0.04, wall - 0.05, f, h0, h1)
    B(TIM, uc - half - 0.12, uc + half + 0.12, wall - 0.05, f + 0.09, h1, h1 + 0.1)
    B(TIM, uc - half - 0.2, uc + half + 0.2, wall - 0.05, f + 0.16, h1 + 0.1, h1 + 0.17)
    lights(uc, half - 0.03, f, h0, h1, n, [h0 + (h1 - h0) * 0.52])
    for e in (-1, 1):                                   # one light in each side
        s = uc + e * (half + 0.045)
        B(GL, s - 0.01, s + 0.01, wall + 0.06, f - 0.06, h0 + 0.08, h1 - 0.08)
    for i in range(brackets):
        x = uc + (half - 0.2) * (2 * i / (brackets - 1) - 1)
        for k, (d, t) in enumerate(((0.9, 0.14), (0.58, 0.16), (0.28, 0.2))):
            z = h0 - 0.24 - (0.0, 0.14, 0.3)[k]
            B(TIM, x - 0.07, x + 0.07, wall - 0.05, wall + out * d, z - t, z)


def front():
    a, b = A0, A1
    c = (a + b) / 2
    # ground floor: dark red brick on a pale band, a strip of small lights right under the beam
    B(BRICK, a + 0.05, b, 0.0, 0.04, 0.95, 2.3)
    B(STONE, a + 0.05, b, 0.0, 0.09, 0.78, 0.95)
    B(BRICK, a + 0.05, b, 0.0, 0.07, -0.6, 0.78)
    B(TIM, a + 0.3, b - 0.35, 0.0, 0.1, 2.22, 2.96)
    lights(c, (b - a) / 2 - 0.4, 0.1, 2.34, 2.9, 20, [])
    B(TIM, a + 0.25, b - 0.3, 0.0, 0.2, 2.16, 2.26)
    # beams and white walls, each floor a little further out
    for z, w0, w1 in ((3.0, 0.0, 0.22), (5.84, 0.22, 0.45)):
        B(TIM, a, b, -0.25, w1 + 0.04, z - 0.02, z + 0.12)
        B(TIM, a - 0.03, b + 0.03, -0.25, w1 + 0.14, z + 0.12, z + 0.22)
        B(TIM, a, b, -0.25, w1 + 0.07, z + 0.22, z + 0.32)
    B(REND, a + 0.04, b - 0.04, -0.25, 0.22, 3.32, 5.84)
    B(REND, a + 0.04, b - 0.04, -0.25, 0.45, 6.16, 8.5)
    for z0, z1, v in ((3.32, 5.84, 0.22), (6.16, 8.5, 0.45)):
        for x in (a + 0.12, b - 0.12):
            B(TIM, x - 0.11, x + 0.11, v, v + 0.07, z0, z1)
            B(TIM, x - 0.14, x + 0.14, -0.2, v - 0.02, (z0 + z1) / 2 - 0.05, (z0 + z1) / 2 + 0.05)
    # first floor: one long oriel of seven lights on four brackets, a row of small high lights each side
    half = 1.95
    oriel(c, half, 0.22, 0.25, 4.2, 5.5, 7, 4)
    for x0, x1 in ((a + 0.25, c - half - 0.25), (c + half + 0.25, b - 0.25)):
        m, h = (x0 + x1) / 2, (x1 - x0) / 2
        B(TIM, x0 - 0.02, x1 + 0.02, 0.22, 0.3, 4.98, 5.62)
        lights(m, h - 0.06, 0.3, 5.06, 5.52, 5, [])
        B(TIM, x0, x1, 0.22, 0.34, 4.9, 4.99)
    for e in (-1, 1):
        x = c + e * (half + 0.12)
        B(TIM, x - 0.08, x + 0.08, 0.22, 0.28, 3.32, 5.8)
        beam(TIM, (c + e * 4.45, 0.25, 4.85), (c + e * 2.25, 0.25, 3.4), 0.06, 0.24)
        B(TIM, c + e * 0.65 - 0.06, c + e * 0.65 + 0.06, 0.22, 0.27, 3.32, 3.95)
    # second floor: a smaller oriel under each gable, studs and braces
    for uc in (a + 2.34, b - 2.34):
        oriel(uc, 0.95, 0.45, 0.36, 7.0, 8.05, 4, 2)
        for e in (-1, 1):
            x = uc + e * 1.2
            B(TIM, x - 0.075, x + 0.075, 0.45, 0.51, 6.16, 8.5)
            beam(TIM, (uc + e * 2.1, 0.48, 7.7), (uc + e * 1.3, 0.48, 6.25), 0.06, 0.18)
        gable(uc, 2.335)
    B(TIM, a - 0.05, b + 0.05, -0.25, 0.6, 8.46, 8.62)
    B(TIM, a - 0.1, b + 0.1, -0.25, 0.72, 8.62, 8.72)


def gable(uc, hw):
    rise = 2.85
    gable_end(REND, 0.5, uc - hw + 0.03, uc + hw - 0.03, 8.72, rise - 0.05, t=0.12, axis="y")
    lwin_v(uc, 0.56, 1, 9.35, 0.72, 0.5)
    B(TIM, uc - 1.1, uc + 1.1, 0.56, 0.62, 9.95, 10.08)
    for e in (-1, 1):
        beam(TIM, (uc + e * 1.6, 0.59, 8.75), (uc + e * 0.75, 0.59, 9.95), 0.06, 0.16)
    gable_roof(TILE, uc - hw, uc + hw, -3.5, 0.6, 8.72, rise, over=0.1, thick=0.15, xover=0.3, axis="y")
    barge_v(0.88, uc, hw, 8.72, rise, over=0.1)
    beam(TIM, (uc, 0.88, 8.72 + rise - 1.0), (uc, 0.88, 8.72 + rise + 0.45), 0.12, 0.12)      # carved post at the point

def build():
    reset()
    # --- main brick body on the mapped outline (turret, glazed bay, porch and back bay added below)
    main = [(-7.1, 0.0), (7.05, 0.0), (7.25, -9.6), (7.45, -12.4), (7.45, -17.5), (7.6, -19.85),
            (-2.4, -19.85), (-2.55, -14.95), (-7.1, -14.95)]
    prism(BRICK, main, -0.6, E)
    # --- the three ranges: tiled roofs, ridges along the street
    gable_roof(TILE, -7.1, 7.1, -7.0, 0.0, E, 4.8, over=0.3, thick=0.15, xover=0.25)
    gable_roof(TILE, -7.1, 7.35, -15.0, -7.0, E, 4.3, over=0.3, thick=0.15, xover=0.25)
    gable_roof(TILE, -2.5, 7.6, -19.85, -15.0, E, 3.0, over=0.3, thick=0.15, xover=0.25)
    B(REND, -2.25, 6.95, -3.45, -0.25, E - 0.1, 8.66)          # third storey behind the timber bays
    # --- High Street front
    B(BRICK, -7.1, -2.3, 0.0, 0.07, -0.6, 0.72)               # brick plinth of the north part
    front()
    B(BRICK, -7.1, -2.3, 0.0, 0.06, 3.1, 3.26)                 # brick string on the north part
    lwin_v(-4.7, 0.0, 1, 0.95, 2.0, 1.45)
    B(TIM, -5.8, -3.6, 0.0, 0.16, 2.4, 2.5)
    lwin_v(-4.7, 0.0, 1, 3.95, 2.1, 1.5)
    B(TIM, -5.85, -3.55, 0.0, 0.18, 5.45, 5.56)
    B(TIM, -5.8, -3.6, 0.0, 0.16, 3.85, 3.95)
    B(TIM, -2.5, -2.36, 0.0, 0.12, 0.5, E)                     # rainwater pipe
    B(TIM, -2.62, -2.24, 0.0, 0.2, E - 0.3, E)                 # its hopper
    # --- north side: brick below, white render and gables above
    B(REND, -7.17, -7.1, -7.0, 0.0, 5.4, E)
    B(REND, -7.17, -7.1, -14.95, -7.0, 3.3, E)
    B(REND, -2.62, -2.55, -19.85, -14.95, 3.3, E)
    gable_end(REND, -7.15, -7.0, 0.0, E, 4.8, t=0.14)
    gable_end(REND, -7.15, -15.0, -7.0, E, 4.3, t=0.14)
    gable_end(REND, -2.55, -19.85, -15.0, E, 3.0, t=0.14)
    barge_u(-7.27, -3.5, 3.5, E, 4.8, 0.3)
    barge_u(-7.27, -11.0, 4.0, E, 4.3, 0.3)
    barge_u(-2.67, -17.425, 2.425, E, 3.0, 0.3)
    lwin_u(-3.5, -7.17, -1, 3.7, 2.2, 1.4)
    lwin_u(-2.6, -7.1, -1, 1.0, 1.5, 1.5)
    lwin_u(-3.5, -7.22, -1, 7.5, 1.3, 1.0)
    lwin_u(-11.0, -7.17, -1, 4.1, 2.4, 1.5)
    lwin_u(-9.6, -7.1, -1, 1.0, 1.6, 1.4)
    lwin_u(-11.0, -7.22, -1, 7.4, 1.3, 0.9)
    lwin_u(-17.5, -2.62, -1, 4.2, 1.5, 1.2)
    lwin_u(-17.5, -2.62, -1, 1.2, 1.2, 1.2)
    # --- back (east): a rendered gable on the middle range; rubble stone, a long window band and render
    gable_roof(TILE, -7.1, -2.4, -15.2, -11.0, E, 3.0, over=0.2, thick=0.15, xover=0.25, axis="y")
    gable_end(REND, -15.02, -7.0, -2.5, E, 3.0, t=0.14, axis="y")
    barge_v(-15.42, -4.75, 2.35, E, 3.0, 0.2)
    lwin_v(-4.75, -14.95, -1, 3.9, 1.8, 1.3)
    lwin_v(-4.75, -14.95, -1, 1.0, 1.6, 1.4)
    lwin_v(-4.75, -15.09, -1, 7.2, 1.1, 0.9)
    B(RAG, -2.4, 7.6, -19.93, -19.85, -0.6, 3.2)
    B(REND, -2.4, 7.6, -19.92, -19.85, 3.8, E)
    lwin_v(2.55, -19.93, -1, 2.0, 8.2, 1.1)
    lwin_v(0.0, -19.92, -1, 4.6, 1.7, 1.0)
    lwin_v(5.0, -19.92, -1, 4.6, 1.7, 1.0)
    # --- garden (south) side: gable ends
    gable_end(BRICK, 7.1, -7.0, 0.0, E, 4.8, t=0.3)
    gable_end(BRICK, 7.3, -15.0, -7.0, E, 4.3, t=0.3)
    gable_end(REND, 7.55, -19.85, -15.0, E, 3.0, t=0.14)
    barge_u(7.67, -17.425, 2.425, E, 3.0, 0.3)
    lwin_u(-11.0, 7.45, 1, 7.4, 1.4, 1.0)
    lwin_u(-11.0, 7.32, 1, 4.9, 1.7, 1.2)           # on the skewed wall (u 7.31-7.37 here), not 5 cm off it
    lwin_u(-17.5, 7.62, 1, 7.3, 1.2, 0.9)
    lwin_u(-18.6, 7.55, 1, 3.8, 1.2, 1.2)
    # chimney breast on the south gable, and the stacks
    B(BRICK, 6.95, 7.35, -2.05, -0.15, -0.6, 8.6)
    B(STONE, 7.35, 7.4, -1.6, -0.6, 7.4, 8.3)                  # stone panel on the breast
    stack(6.5, -1.1, 6.0, 13.3, 1.3, 1.8)
    stack(1.6, -7.0, 7.4, 13.4)
    stack(-1.3, -7.0, 7.4, 13.1)
    stack(3.6, -14.0, 7.2, 12.6)
    # --- octagonal stair turret: four stages of brick with moulded strings, small lights, gabled cap
    tu, tv = 6.3, -3.2
    octo(WASH, tu, tv, 1.75, -0.6, 7.95)
    octo(TOWER, tu, tv, 1.75, 7.95, 10.3)
    for h, g in ((2.55, 0.12), (2.71, 0.06), (5.2, 0.12), (5.36, 0.06), (7.85, 0.13), (8.01, 0.06)):
        octo(STONE, tu, tv, 1.75 + g, h, h + (0.16 if g > 0.1 else 0.09))
    ap = 1.75 * math.cos(math.radians(22.5))
    def alight(a, h):
        """A small round-headed light in a stone frame with a hood, on the tower face looking along angle a."""
        ar = math.radians(a)
        def on(key, side, z, w, ht, d):
            box(key, tu + ap * math.cos(ar) - side * math.sin(ar), tv + ap * math.sin(ar) + side * math.cos(ar), z, 2 * d, w, ht, ar)
        steps = ((0.0, 0.62, 0.66), (0.66, 0.58, 0.08), (0.74, 0.48, 0.07), (0.81, 0.34, 0.06), (0.87, 0.18, 0.04))
        on(STONE, 0, h - 0.12, 0.98, 0.12, 0.09)
        for z, w, ht in steps:
            on(STONE, 0, h + z, w + 0.26, ht + 0.12, 0.06)
        g = pane()
        for z, w, ht in steps:
            on(g, 0, h + z, w, ht, 0.075)
        on(STONE, 0, h, 0.05, 0.86, 0.09)
        for z in (0.24, 0.48, 0.7):
            on("#23282c", 0, h + z, 0.56 if z < 0.6 else 0.5, 0.02, 0.08)
        on(TOWER, 0, h + 1.12, 1.02, 0.1, 0.13)
        for s in (-1, 1):
            on(TOWER, s * 0.47, h + 0.78, 0.09, 0.36, 0.13)
    for a in (0.0, 45.0):
        for h in (3.45, 6.05):
            alight(a, h)
    alight(0.0, 8.72)
    box(STONE, tu + ap, tv, 1.55, 0.14, 0.8, 0.62)              # stone tablet
    box("#b9b09c", tu + ap, tv, 1.62, 0.18, 0.66, 0.48)
    B(TOWER, tu - 1.75, tu + 1.75, tv - 1.75, tv + 1.75, 10.1, 11.5)   # corbelled square top stage
    B(STONE, tu - 1.85, tu + 1.85, tv - 1.85, tv + 1.85, 10.1, 10.24)
    for d in (-0.75, 0.0, 0.75):
        lwin_u(tv + d, tu + 1.75, 1, 10.55, 0.45, 0.7)
    gable_roof(TILE, tu - 1.75, tu + 1.75, tv - 1.75, tv + 1.75, 11.5, 1.6, over=0.2, thick=0.12, xover=0.2)
    gable_end(REND, tu + 1.7, tv - 1.75, tv + 1.75, 11.5, 1.6, t=0.12)
    gable_end(BRICK, tu - 1.7, tv - 1.75, tv + 1.75, 11.5, 1.6, t=0.12)
    barge_u(tu + 1.92, tv, 1.75, 11.5, 1.6, 0.2)
    # --- three-storey glazed bay beside the turret, under a tiled cap
    bu, bv, R = 6.4, -7.25, 1.6
    octo(BRICK, bu, bv, R, -0.6, 8.5)
    apb = R * math.cos(math.radians(22.5))
    fw = 2 * R * math.sin(math.radians(22.5))
    for h in (0.9, 3.75, 6.5):
        octo(TIM, bu, bv, R + 0.1, h - 0.14, h)
        octo(TIM, bu, bv, R + 0.1, h + 1.75, h + 1.89)
        for a in (-45.0, 0.0, 45.0):
            ar = math.radians(a)
            cx, cy = bu + (apb + 0.02) * math.cos(ar), bv + (apb + 0.02) * math.sin(ar)
            box(pane(), cx, cy, h, fw - 0.12, 0.04, 1.75, ar + math.pi / 2)
            mx, my = bu + (apb + 0.05) * math.cos(ar), bv + (apb + 0.05) * math.sin(ar)
            box(TIM, mx, my, h, 0.07, 0.04, 1.75, ar + math.pi / 2)            # mullion
            box(TIM, mx, my, h + 0.85, fw - 0.1, 0.04, 0.07, ar + math.pi / 2)  # transom
        for a in (-67.5, -22.5, 22.5, 67.5):
            ar = math.radians(a)
            box(TIM, bu + R * math.cos(ar), bv + R * math.sin(ar), h, 0.16, 0.16, 1.75, ar)   # corner posts
    octo(TIM, bu, bv, R + 0.12, 8.5, 8.62)
    octo_cap(TILE, bu, bv, R + 0.3, 8.62, 1.6)
    # --- porch: brick with a hipped tiled roof and a pedimented stone doorway
    B(BRICK, 7.2, 8.85, -12.3, -9.7, -0.6, 3.6)
    hip_roof(TILE, 7.2, 8.85, -12.3, -9.7, 3.6, 1.0, over=0.15)
    B(STONE, 8.85, 8.97, -11.9, -10.1, -0.6, 2.7)
    B("#2b2019", 8.97, 9.0, -11.45, -10.55, 0.0, 2.2)
    gable_end(STONE, 8.93, -12.05, -9.95, 2.7, 0.55, t=0.16)
    lwin_v(8.05, -9.7, 1, 1.2, 0.9, 1.2)
    lwin_v(8.05, -12.3, -1, 1.2, 0.9, 1.2)
    # --- second bay towards the back, with a lean-to tiled top
    B(BRICK, 7.4, 8.5, -17.3, -14.5, -0.6, 6.0)
    lwin_u(-15.9, 8.5, 1, 1.0, 2.4, 1.4)
    lwin_u(-15.9, 8.5, 1, 3.8, 2.4, 1.4)
    poly(BRICK, [(7.4, -17.3, 6.0), (8.5, -17.3, 6.0), (7.4, -17.3, 6.85), (7.4, -14.5, 6.0), (8.5, -14.5, 6.0), (7.4, -14.5, 6.85)],
         [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
    beam(TILE, (7.25, -15.9, 6.98), (8.7, -15.9, 6.0), 3.2, 0.12)
    # --- railings along the whole garden, from the house to the shop beyond, with the iron gate and its lantern
    before = set(bpy.context.scene.objects)
    line = lambda u: -1.09 - (u - 10.83) * 0.1153        # slants back to the corner of the shop (#299)
    g0, g1, end = 12.65, 15.6, 20.35
    def rail(u, h, z=0.0, r=0.018):
        v = line(u)
        B(IRON, u - r, u + r, v - r, v + r, z, h)
    for a, b in ((8.05, g0 - 0.2), (g1 + 0.2, end)):
        for h in (0.3, 1.45):
            beam(IRON, (a, line(a), h), (b, line(b), h), 0.05, 0.05)
        beam("#a9a294", (a, line(a), -0.2), (b, line(b), -0.2), 0.3, 0.62)     # low kerb
        n = int((b - a) / 0.17)
        for i in range(n + 1):
            u = a + (b - a) * i / n
            if i % 14 == 0:
                rail(u, 1.75, -0.3, 0.035)
                cyl(IRON, u, line(u), 1.75, 0.12, 0.055, 6, 0.02)
            else:
                rail(u, 1.62)
                cyl(IRON, u, line(u), 1.62, 0.11, 0.035, 4, 0.0)              # spear head
    for c in (g0, g1):                                  # open lattice piers
        for du in (-0.17, 0.17):
            for dv in (-0.17, 0.17):
                B(IRON, c + du - 0.03, c + du + 0.03, line(c) + dv - 0.03, line(c) + dv + 0.03, -0.3, 2.75)
        for z in (0.1, 0.95, 1.8, 2.62):
            B(IRON, c - 0.21, c + 0.21, line(c) - 0.21, line(c) + 0.21, z, z + 0.06)
        for k in range(4):
            z = 0.16 + 0.85 * k
            if k < 3:
                for s in (-1, 1):
                    beam(IRON, (c - 0.17, line(c) + s * 0.17, z), (c + 0.17, line(c) + s * 0.17, z + 0.79), 0.03, 0.03)
        cyl(IRON, c, line(c), 2.68, 0.22, 0.16, 8, 0.05)
        cyl(IRON, c, line(c), 2.88, 0.2, 0.09, 8, 0.0)
    m, vm = (g0 + g1) / 2, line((g0 + g1) / 2)
    P = lambda u, z: (u, line(u), z)
    def scroll(u, z, r, turn, s):
        """A curl of thin iron."""
        q = [P(u + s * r * (1 - 0.075 * i) * math.cos(turn + 0.62 * i), z + r * (1 - 0.075 * i) * math.sin(turn + 0.62 * i)) for i in range(11)]
        for x, y in zip(q, q[1:]):
            beam(IRON, x, y, 0.03, 0.03)
    for z in (2.35, 2.6):
        beam(IRON, P(g0, z), P(g1, z), 0.05, 0.05)
    for i in range(1, 8):
        u = g0 + (g1 - g0) * i / 8
        beam(IRON, P(u, 2.35), P(u, 2.6), 0.03, 0.03)
    for s in (-1, 1):                                   # the crest rises in curls to the lantern
        arcs = [P(m + s * 1.25 * t, 2.62 + 0.78 * (1 - t) ** 1.6) for t in (1.0, 0.8, 0.6, 0.4, 0.2, 0.08)]
        for x, y in zip(arcs, arcs[1:]):
            beam(IRON, x, y, 0.045, 0.045)
        scroll(m + s * 1.12, 2.74, 0.1, 0.5, s)
        scroll(m + s * 0.74, 3.0, 0.12, 0.6, -s)
        scroll(m + s * 0.36, 3.2, 0.13, 0.9, s)
        scroll(m + s * 0.92, 2.82, 0.17, -0.8, s)
        scroll(m + s * 0.55, 2.92, 0.23, -0.6, s)
        scroll(m + s * 0.2, 2.86, 0.16, 0.4, -s)
        # the two leaves stand open, folded back into the garden
        h0 = g0 + 0.2 if s < 0 else g1 - 0.2
        q = lambda t: (h0 + s * -0.12 * t, line(h0) - 0.1 - 1.12 * t)
        for z in (0.12, 1.05, 2.05):
            beam(IRON, (*q(0), z), (*q(1), z), 0.045, 0.045)
        for i in range(9):
            x = q(i / 8)
            B(IRON, x[0] - 0.014, x[0] + 0.014, x[1] - 0.014, x[1] + 0.014, 0.08, 2.15 if i % 8 else 2.3)
    lz = 3.42                                           # four-sided lantern, wider at the top, under a pointed cap
    cyl(IRON, m, vm, lz - 0.12, 0.12, 0.05, 6, 0.12)
    cyl("rc_lamp", m, vm, lz, 0.4, 0.2, 4, 0.42)
    for i in range(4):
        t = math.pi / 2 * i
        beam(IRON, (m + 0.205 * math.cos(t), vm + 0.205 * math.sin(t), lz), (m + 0.425 * math.cos(t), vm + 0.425 * math.sin(t), lz + 0.4), 0.03, 0.03)
    cyl(IRON, m, vm, lz + 0.4, 0.06, 0.52, 4, 0.52)
    cyl(IRON, m, vm, lz + 0.46, 0.2, 0.46, 4, 0.16)
    cyl(IRON, m, vm, lz + 0.66, 0.1, 0.16, 6, 0.1)
    cyl(IRON, m, vm, lz + 0.76, 0.16, 0.04, 5, 0.0)
    for ob in set(bpy.context.scene.objects) - before:      # the pavement here lies about 0.4 m above the house floor
        for vt in ob.data.vertices:
            vt.co.z += 0.4

def to_map():
    """Map every vertex from the house frame (u, v, h) to Blender (x = game x - OX, y = -(game z - OZ))."""
    for ob in list(bpy.context.scene.objects):
        if ob.type != "MESH":
            continue
        me = ob.data
        for vt in me.vertices:
            u, v, h = vt.co
            vt.co = Vector((AX[0] * u + AY[0] * v, -(AX[1] * u + AY[1] * v), h))
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.reverse_faces(bm, faces=bm.faces)       # the map is a mirror of the house frame
        bm.to_mesh(me)
        bm.free()
        me.update()


def extra_views(name):
    if not EXTRA:
        return
    sc = bpy.context.scene
    co = sc.camera
    ob = bpy.data.objects[name]
    bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    mid = sum(bb, Vector()) / 8.0
    dist = (co.location - mid).length
    for tag, d in (("street_north", (-1.355, 0.405, 0.55)), ("garden_back", (1.355, -0.405, 0.55)),
                   ("back", (0.88, 0.475, 0.5)), ("south", (0.475, -0.88, 0.35))):
        dd = Vector(d).normalized()
        co.location = mid + dd * dist
        co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(EXTRA, "eg_%s.png" % tag)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    out = []
    try:
        build()
        to_map()
        # camera from the street and the garden corner (street +v, south +u)
        out.append(finish("se2_eastgate_house", cam=(-0.45, -1.0, 0.45), lens=45, zoom=0.85))
        extra_views("se2_eastgate_house")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
