# Eastgate House (1590-91), High Street, Rochester: Elizabethan red-brick town house with two jettied,
# timber-framed gabled bays to the High Street, white rendered gables to the north, and on the garden
# (south) side the chimney gable, the octagonal brick stair turret, a three-storey glazed bay, the porch
# with its stone doorway and a second bay. Built on the mapped footprint (OpenStreetMap, data/tiles/t_-2_0)
# and exported as glTF for Godot.
# Run: blender-launcher.exe --background --python tools/blender/lm_eastgate_house.py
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

LOG = os.path.join(kit.HERE, "eastgate_house.log")
EXTRA = os.environ.get("EG_EXTRA_VIEWS", "")   # folder for extra check renders (not part of the asset)

OX, OZ, Y0 = -1656.83, 310.94, 5.35
AX = (0.475, 0.88)        # game +u
AY = (-0.88, 0.475)       # game +v

BRICK = "ch_brick_red"
TILE = "ch_tile"
REND = "ch_render"
STONE = "ch_ashlar_lt"
RAG = "ch_rag"
TIM = "#1d1b19"           # black-painted timber
GL = "#1b2228"            # leaded lights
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
    B(GL, uc - w / 2 + 0.08, uc + w / 2 - 0.08, vf + s * 0.07, vf + s * 0.09, h0 + 0.08, h0 + ht - 0.08)
    n = max(1, int(round(w / 0.55)))
    for i in range(1, n):
        x = uc - w / 2 + w * i / n
        B(TIM, x - 0.035, x + 0.035, vf + s * 0.09, vf + s * 0.12, h0 + 0.08, h0 + ht - 0.08)
    if ht > 1.25:
        z = h0 + ht * 0.55
        B(TIM, uc - w / 2 + 0.08, uc + w / 2 - 0.08, vf + s * 0.09, vf + s * 0.12, z, z + 0.07)


def lwin_u(vc, uf, s, h0, w, ht):
    """The same on a wall face at u = uf looking along s*u."""
    B(TIM, uf, uf + s * 0.07, vc - w / 2, vc + w / 2, h0, h0 + ht)
    B(GL, uf + s * 0.07, uf + s * 0.09, vc - w / 2 + 0.08, vc + w / 2 - 0.08, h0 + 0.08, h0 + ht - 0.08)
    n = max(1, int(round(w / 0.55)))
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


def jetty_bay(uc):
    """One jettied timber-framed bay of the High Street front, W = 4.5 m wide."""
    hw = 2.25
    # ground floor: long mullioned window with a stone sill, jetty brackets
    lwin_v(uc, 0.0, 1, 1.35, 3.7, 1.35)
    B(STONE, uc - 1.95, uc + 1.95, 0.0, 0.2, 1.21, 1.35)
    for e in (-1, 1):
        B(TIM, uc + e * 0.9 - 0.08, uc + e * 0.9 + 0.08, 0.0, 0.5, 2.7, 3.0)
        B(TIM, uc + e * (hw - 0.3) - 0.08, uc + e * (hw - 0.3) + 0.08, 0.0, 0.5, 2.7, 3.0)
    # first floor
    B(TIM, uc - hw, uc + hw, -0.25, 0.55, 3.0, 3.32)
    B(REND, uc - hw + 0.05, uc + hw - 0.05, -0.25, 0.45, 3.32, 5.82)
    # second floor, jettied again
    B(TIM, uc - hw, uc + hw, -0.25, 0.95, 5.82, 6.12)
    B(REND, uc - hw + 0.05, uc + hw - 0.05, -0.25, 0.85, 6.12, 8.42)
    B(TIM, uc - hw - 0.05, uc + hw + 0.05, -0.25, 1.0, 8.42, 8.66)              # tie beam under the gable
    for e in (-1, 1):
        cu = uc + e * (hw - 0.17)
        B(TIM, cu - 0.12, cu + 0.12, 0.45, 0.53, 3.32, 5.82)                       # corner posts
        B(TIM, cu - 0.12, cu + 0.12, 0.85, 0.93, 6.12, 8.42)
        B(TIM, uc + e * 1.5 - 0.075, uc + e * 1.5 + 0.075, 0.45, 0.51, 3.32, 5.82)  # studs by the oriels
        B(TIM, uc + e * 1.25 - 0.075, uc + e * 1.25 + 0.075, 0.85, 0.91, 6.12, 8.42)
        beam(TIM, (uc + e * 1.95, 0.48, 5.75), (uc + e * 1.6, 0.48, 3.4), 0.06, 0.15)   # braces
        beam(TIM, (uc + e * 1.95, 0.88, 8.35), (uc + e * 1.35, 0.88, 6.2), 0.06, 0.15)
        # timber framing on the jetty sides
        su = uc + e * (hw - 0.05)
        B(TIM, su - 0.04, su + 0.04, -0.2, 0.45, 4.5, 4.62)
        B(TIM, su - 0.04, su + 0.04, -0.2, 0.85, 7.2, 7.32)
    # oriels: shallow on the first floor, deeper on the second
    B(TIM, uc - 1.5, uc + 1.5, 0.4, 0.8, 3.83, 3.95)
    B(TIM, uc - 1.4, uc + 1.4, 0.45, 0.75, 3.95, 5.45)
    B(GL, uc - 1.3, uc + 1.3, 0.75, 0.78, 4.07, 5.33)
    B(TIM, uc - 1.5, uc + 1.5, 0.4, 0.8, 5.45, 5.55)
    for i in range(-2, 3):
        B(TIM, uc + i * 0.52 - 0.035, uc + i * 0.52 + 0.035, 0.78, 0.81, 4.07, 5.33)
    B(TIM, uc - 1.3, uc + 1.3, 0.78, 0.81, 4.72, 4.79)
    B(TIM, uc - 1.25, uc + 1.25, 0.8, 1.3, 6.43, 6.55)
    B(TIM, uc - 1.15, uc + 1.15, 0.85, 1.25, 6.55, 7.9)
    B(GL, uc - 1.05, uc + 1.05, 1.25, 1.28, 6.67, 7.78)
    B(TIM, uc - 1.25, uc + 1.25, 0.8, 1.3, 7.9, 8.0)
    for i in range(-1, 2):
        B(TIM, uc + i * 0.52 - 0.035, uc + i * 0.52 + 0.035, 1.28, 1.31, 6.67, 7.78)
    B(TIM, uc - 1.05, uc + 1.05, 1.28, 1.31, 7.27, 7.34)
    # gable: white plaster with a small window, tiled roof running back into the main roof, bargeboards
    gable_end(REND, 0.92, uc - hw + 0.05, uc + hw - 0.05, 8.66, 2.8, t=0.12, axis="y")
    lwin_v(uc, 0.98, 1, 9.15, 1.0, 0.8)
    B(TIM, uc - 0.85, uc + 0.85, 0.98, 1.04, 10.2, 10.33)
    gable_roof(TILE, uc - hw, uc + hw, -3.5, 1.0, 8.66, 2.8, over=0.12, thick=0.15, xover=0.3, axis="y")
    barge_v(1.27, uc, hw, 8.66, 2.8, over=0.12)
    # pendant finial at the apex
    B(TIM, uc - 0.07, uc + 0.07, 1.2, 1.34, 10.9, 11.85)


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
    B(STONE, -7.1, 7.05, 0.0, 0.08, -0.6, 0.5)                 # stone plinth
    jetty_bay(0.0)
    jetty_bay(4.7)
    B(BRICK, -7.1, -2.3, 0.0, 0.06, 3.1, 3.26)                 # brick string on the north part
    lwin_v(-4.7, 0.0, 1, 1.2, 1.6, 1.5)
    lwin_v(-4.7, 0.0, 1, 3.9, 2.4, 1.5)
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
    octo(BRICK, tu, tv, 1.75, -0.6, 10.3)
    for h in (2.55, 5.2, 7.85):
        octo(BRICK, tu, tv, 1.88, h, h + 0.2)
    ap = 1.75 * math.cos(math.radians(22.5))
    for h in (1.1, 3.5, 6.1, 8.6):
        lwin_u(tv, tu + ap, 1, h, 0.62, 0.95)
    B(BRICK, tu - 1.75, tu + 1.75, tv - 1.75, tv + 1.75, 10.1, 11.5)   # corbelled square top stage
    B(BRICK, tu - 1.85, tu + 1.85, tv - 1.85, tv + 1.85, 10.1, 10.3)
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
            box(GL, cx, cy, h, fw - 0.12, 0.04, 1.75, ar + math.pi / 2)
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
    # --- garden railings and gate along the High Street, south of the house
    for u in (7.4, 9.7, 11.3, 12.9):
        B(IRON, u - 0.08, u + 0.08, 0.02, 0.18, -0.3, 2.3 if 9.0 < u < 12.0 else 1.9)
    for h in (0.25, 1.6):
        B(IRON, 7.4, 9.7, 0.08, 0.12, h, h + 0.06)
        B(IRON, 9.7, 11.3, 0.08, 0.12, h, h + 0.06)
        B(IRON, 11.3, 12.9, 0.08, 0.12, h, h + 0.06)
    for i in range(30):
        u = 7.55 + i * 0.18
        B(IRON, u - 0.018, u + 0.018, 0.082, 0.118, 0.0, 1.8)
    beam(IRON, (9.7, 0.1, 2.3), (10.5, 0.1, 3.0), 0.06, 0.07)                 # overthrow
    beam(IRON, (10.5, 0.1, 3.0), (11.3, 0.1, 2.3), 0.06, 0.07)
    B("#f0e6c0", 10.3, 10.7, -0.1, 0.3, 3.0, 3.5)
    B(IRON, 10.25, 10.75, -0.15, 0.35, 3.5, 3.62)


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
        out.append(finish("eastgate_house", cam=(-0.45, -1.0, 0.45), lens=45, zoom=0.85))
        extra_views("eastgate_house")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
