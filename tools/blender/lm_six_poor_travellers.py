# The Six Poor Travellers' House (Richard Watts' Charity, 1579; front refaced in the 18th century),
# 97 High Street, Rochester: a narrow pale rendered front of two storeys and attics under three equal coped
# gables, central doorway with the charity's tablet over it, mullioned leaded casements in stone surrounds,
# a tiled roof behind and a lower rear range running back to the courtyard. Built on the mapped footprint
# (OpenStreetMap, data/tiles/t_-2_0) and exported as glTF for Godot.
# Run: blender-launcher.exe --background --python tools/blender/lm_six_poor_travellers.py
#
# Everything is modelled in the house's own frame (the frame scripts/lm_rochester.gd _six_poor_travellers()
# used with _front):
#   u = metres along the High Street front, +u to the south (game axis (0.5496, 0.8354)),
#   v = metres across it, +v out towards the street (game axis (-0.8354, 0.5496)),
#   h = metres above Y0.
# At the end every vertex is mapped to Blender (x = game x - OX, y = -(game z - OZ), z = h).
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, cyl, beam, gable_roof, gable_end, finish, reset

LOG = os.path.join(kit.HERE, "six_poor_travellers.log")
EXTRA = os.environ.get("SPT_EXTRA_VIEWS", "")   # folder for extra check renders (not part of the asset)

OX, OZ, Y0 = -1754.8, 146.8, 6.2
AX = (0.5496, 0.8354)     # game +u
AY = (-0.8354, 0.5496)    # game +v

# mapped footprint (game x, z), first point = the SKIP entry
FOOT = [(-1744.5, 134.7), (-1742.2, 139.0), (-1743.0, 139.9), (-1740.8, 142.6), (-1744.3, 145.0),
        (-1752.3, 150.6), (-1757.3, 143.0), (-1756.8, 142.7)]

REND = "ch_render"
STONE = "ch_ashlar_lt"
TILE = "ch_tile"
BRICK = "ch_brick_old"
GL = "#1b2228"            # leaded lights
LEAD = "#4a4f52"
DOOR = "#3e2a1c"
PIPE = "#2a2d30"
POT = "#9a4b2e"

E = 6.4                   # eaves / foot of the front gables
TOP = 9.1                 # gable apexes and main ridge (mapped roof height 9.1 m)
D = 6.0                   # depth of the front range
GW = 9.1 / 3              # width of each gable


def B(key, u0, u1, v0, v1, h0, h1):
    return box(key, (u0 + u1) * 0.5, (v0 + v1) * 0.5, min(h0, h1), abs(u1 - u0), abs(v1 - v0), abs(h1 - h0))


def uv(p):
    dx, dz = p[0] - OX, p[1] - OZ
    return (dx * AX[0] + dz * AX[1], dx * AY[0] + dz * AY[1])


def casement(uc, h0, w, ht, lights=2, hood=True):
    """Stone-mullioned leaded casement on the front (face v = 0), with sill and label hood."""
    f = 0.11
    B(GL, uc - w / 2, uc + w / 2, 0.0, 0.02, h0, h0 + ht)
    B(STONE, uc - w / 2 - f, uc - w / 2, 0.0, 0.09, h0, h0 + ht)
    B(STONE, uc + w / 2, uc + w / 2 + f, 0.0, 0.09, h0, h0 + ht)
    B(STONE, uc - w / 2 - f, uc + w / 2 + f, 0.0, 0.09, h0 + ht, h0 + ht + f)
    B(STONE, uc - w / 2 - 0.16, uc + w / 2 + 0.16, 0.0, 0.14, h0 - 0.1, h0)        # sill
    for i in range(1, lights):
        x = uc - w / 2 + w * i / lights
        B(STONE, x - 0.05, x + 0.05, 0.0, 0.08, h0, h0 + ht)                     # mullion
    if ht > 1.1:
        z = h0 + ht * 0.62
        B(STONE, uc - w / 2, uc + w / 2, 0.0, 0.07, z, z + 0.08)                 # transom
    # lead cames: a few thin verticals and horizontals in each light
    n = lights * 2
    for i in range(n):
        x = uc - w / 2 + w * (i + 0.5) / n
        B(LEAD, x - 0.012, x + 0.012, 0.02, 0.035, h0 + 0.02, h0 + ht - 0.02)
    k = max(2, int(ht / 0.3))
    for j in range(1, k):
        z = h0 + ht * j / k
        B(LEAD, uc - w / 2, uc + w / 2, 0.02, 0.035, z - 0.012, z + 0.012)
    if hood:
        B(STONE, uc - w / 2 - 0.24, uc + w / 2 + 0.24, 0.0, 0.17, h0 + ht + f, h0 + ht + f + 0.12)
        for e in (-1, 1):
            B(STONE, uc + e * (w / 2 + 0.18) - 0.06, uc + e * (w / 2 + 0.18) + 0.06, 0.0, 0.15,
              h0 + ht - 0.15, h0 + ht + f)


def slope_prism(key, pts, z0, ztop):
    """Upright prism on a plan outline whose top at each corner is ztop(v) (a sloping top)."""
    r = list(pts)
    area = sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))
    if area < 0:
        r.reverse()
    n = len(r)
    vs = [(u, v, z0) for u, v in r] + [(u, v, ztop(v)) for u, v in r]
    fs = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    fs += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return poly(key, vs, fs)


def stack(u, v, h0, h1, su=0.9, sv=1.2):
    B(BRICK, u - su / 2, u + su / 2, v - sv / 2, v + sv / 2, h0, h1)
    B(BRICK, u - su / 2 - 0.08, u + su / 2 + 0.08, v - sv / 2 - 0.08, v + sv / 2 + 0.08, h1 - 0.25, h1)
    for e in (-0.3, 0.3):
        cyl(POT, u, v + e * sv / 1.2 * 1.0, h1, 0.55, 0.15, 8, 0.12)


def build():
    reset()
    # The mapped outline (in this frame): front u -4.55..4.55 at v = 0, north side u ~ -4.5, south side
    # u 4.55 -> 4.2, back v ~ -15.2 (north half) / -13.8 (south half). Split into the front range (v > -D),
    # the rear range (to v = -13.8) and a small outshut behind its north half.
    us = lambda v: 4.55 + (4.27 - 4.55) * v / -9.76      # south side
    prism(REND, [(-4.55, 0.0), (4.55, 0.0), (us(-D), -D), (-4.50, -D), (-4.52, -0.58)], -0.6, E)
    prism(BRICK, [(-4.50, -D), (us(-D), -D), (4.27, -9.76), (4.2, -13.8), (-4.46, -13.8)], -0.6, 5.0)
    # outshut behind the north half, on the mapped back line (P0 -> P1 -> P2), its walls cut to the lean-to slope
    lean = lambda v: 3.75 + (v + 13.8) * (0.85 / 1.5)
    ol = [(-4.46, -13.8), (0.68, -13.8), (0.41, -14.81), (-4.45, -15.25)]
    slope_prism(BRICK, ol, -0.6, lean)
    rf = [(-4.58, -15.37), (0.53, -14.93), (0.80, -13.8), (-4.58, -13.8)]
    poly(TILE, [(u, v, lean(v) + 0.03) for u, v in rf], [(0, 1, 2, 3)])                          # outshut lean-to
    # main roof of the front range, ridge along the street, with its side gables
    gable_roof(TILE, -4.55, 4.55, -D, 0.0, E, TOP - E, over=0.05, thick=0.15, xover=0.0)
    for ue in (-4.42, 4.4):
        gable_end(REND, ue, -D, 0.0, E, TOP - E, t=0.25)
    # rear range roof, ridge running back to the courtyard
    gable_roof(TILE, -4.5, 4.25, -13.8, -D + 0.3, 5.0, 2.6, over=0.25, thick=0.15, xover=0.2, axis="y")
    gable_end(BRICK, -13.8, -4.46, 4.2, 5.0, 2.6, t=0.25, axis="y")
    # back windows and door (courtyard side)
    B(STONE, 1.6, 3.0, -13.9, -13.8, 1.0, 2.4)
    B(GL, 1.7, 2.9, -13.95, -13.9, 1.1, 2.3)
    for uc in (-2.2, 2.3):                     # upper windows kept above the lean-to (3.75 at the wall)
        B(STONE, uc - 0.6, uc + 0.6, -13.9, -13.8, 3.9, 4.85)
        B(GL, uc - 0.5, uc + 0.5, -13.95, -13.9, 4.0, 4.75)
    for uc in (-0.4, 0.4):
        B(GL, uc - 0.25, uc + 0.25, -13.95, -13.88, 5.6, 6.3)
    # door and window on the outshut's slanted back wall (line P0 -> P1)
    a = math.atan2(0.44, 4.86)
    nu, nv = math.sin(a), -math.cos(a)
    for key, uc, w, h0, h1 in ((DOOR, -2.5, 1.0, 0.0, 2.1), (GL, -0.4, 1.0, 1.0, 2.2)):
        vb = -15.25 + (uc + 4.45) * math.tan(a)
        box(key, uc + nu * 0.02, vb + nv * 0.02, h0, w, 0.05, h1 - h0, rot=a)
    # windows on the long south (courtyard) side of the rear range
    for vc in (-8.0, -11.0):
        uw = max(us(vc + 0.6), 4.27) if vc > -9.7 else 4.27
        B(STONE, uw - 0.02, uw + 0.08, vc - 0.6, vc + 0.6, 1.0, 2.4)
        B(GL, uw + 0.08, uw + 0.11, vc - 0.5, vc + 0.5, 1.1, 2.3)
        B(STONE, uw - 0.02, uw + 0.08, vc - 0.5, vc + 0.5, 3.0, 4.2)
        B(GL, uw + 0.08, uw + 0.11, vc - 0.4, vc + 0.4, 3.1, 4.1)

    # --- the three front gables: rendered, stone-coped, with kneelers and finials
    for i in range(3):
        uc = (i - 1) * GW
        gable_end(REND, -0.15, uc - GW / 2, uc + GW / 2, E, TOP - E, t=0.3, axis="y")
        gable_roof(TILE, uc - GW / 2, uc + GW / 2, -3.0, -0.3, E, TOP - E, over=0.0, thick=0.15, xover=0.0, axis="y")
        k = (TOP - E) / (GW / 2)
        for e in (-1, 1):
            beam(STONE, (uc + e * (GW / 2 - 0.02), -0.15, E + 0.12), (uc, -0.15, TOP + 0.12), 0.42, 0.18)
        B(STONE, uc - 0.12, uc + 0.12, -0.32, 0.03, TOP + 0.1, TOP + 0.3)                       # finial base
        cyl(STONE, uc, -0.15, TOP + 0.3, 0.45, 0.1, 8, 0.03)
    for uend in (-4.55, 4.55):                                                                    # kneelers
        s = 1 if uend < 0 else -1
        B(STONE, uend if s > 0 else uend - 0.3, uend + 0.3 if s > 0 else uend, -0.35, 0.12, E - 0.05, E + 0.35)
    for uj in (-GW / 2, GW / 2):                                                                  # valley kneelers
        B(STONE, uj - 0.2, uj + 0.2, -0.35, 0.12, E - 0.05, E + 0.3)
    # small attic windows in the side gables, a carved roundel in the middle one
    for uc in (-GW, GW):
        casement(uc, 6.85, 0.85, 0.85, lights=2, hood=False)
    beam(STONE, (0.0, 0.0, 7.55), (0.0, 0.1, 7.55), 0.48, verts=14)
    beam("#cfc5ad", (0.0, 0.1, 7.55), (0.0, 0.13, 7.55), 0.34, verts=10)

    # --- front wall dressings
    B(STONE, -4.6, 4.6, 0.0, 0.1, -0.6, 0.45)                       # plinth
    B(STONE, -4.6, 4.6, 0.0, 0.12, 3.15, 3.3)                       # first-floor string
    B(STONE, -4.62, 4.62, 0.0, 0.22, 6.22, E + 0.02)                # cornice under the gables
    for uq in (-4.4, 4.4):                                          # end pilaster strips
        B(STONE, uq - 0.16, uq + 0.16, 0.0, 0.07, 0.45, 6.22)
    for uq in (-GW / 2, GW / 2):                                    # strips between the bays
        B(STONE, uq - 0.1, uq + 0.1, 0.0, 0.05, 0.45, 6.22)
    # ground floor: two windows and the central doorway
    for uc in (-GW, GW):
        casement(uc, 0.95, 1.25, 1.45, lights=2)
    casement(0.0, 3.85, 1.25, 1.45, lights=2)
    for uc in (-GW, GW):
        casement(uc, 3.85, 1.25, 1.45, lights=2)
    B(DOOR, -0.55, 0.55, 0.0, 0.05, 0.0, 2.25)                      # panelled door
    for z0, z1 in ((0.25, 1.05), (1.25, 2.05)):
        for e in (-1, 1):
            B("#4f3826", e * 0.27 - 0.18, e * 0.27 + 0.18, 0.05, 0.07, z0, z1)
    for e in (-1, 1):                                               # stone doorcase
        B(STONE, e * 0.55 - (0.18 if e < 0 else 0), e * 0.55 + (0.18 if e > 0 else 0), 0.0, 0.12, 0.0, 2.25)
    B(STONE, -0.8, 0.8, 0.0, 0.25, 2.25, 2.42)                      # hood
    B(STONE, -0.7, 0.7, 0.0, 0.06, 2.42, 2.52)
    B(STONE, -0.12, 0.12, 0.0, 0.05, 0.0, 0.15)                     # step
    B(STONE, -0.75, 0.75, 0.0, 0.35, -0.6, 0.12)
    # the charity's inscribed tablet over the door, and a small carved panel by the right window
    B(STONE, -0.6, 0.6, 0.0, 0.1, 2.58, 3.12)
    B("#cfc5ad", -0.5, 0.5, 0.1, 0.12, 2.65, 3.05)
    for j in range(4):
        z = 2.72 + j * 0.09
        B("#5a5247", -0.42, 0.42, 0.12, 0.125, z, z + 0.03)
    B(STONE, GW - 0.3, GW + 0.3, 0.0, 0.08, 2.55, 3.05)
    # rainwater pipes and hoppers at both ends
    for up in (-4.42, 4.42):
        B(PIPE, up - 0.05, up + 0.05, 0.07, 0.17, -0.1, 6.15)
        B(PIPE, up - 0.13, up + 0.13, 0.03, 0.27, 5.85, 6.2)
    # grilles in the plinth
    for uc in (-GW, GW):
        B("#1e2124", uc - 0.35, uc + 0.35, 0.1, 0.11, 0.05, 0.2)
    # --- chimney stacks on the party walls
    stack(-4.0, -3.0, 7.5, 10.4)          # kept inside the side gables' outer faces
    stack(4.0, -3.0, 7.5, 10.4)
    stack(-3.9, -10.0, 4.5, 8.6, 0.8, 0.9)


def to_map():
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
    # Blender directions of +v (street) and +u (south)
    vx, vy = AY[0], -AY[1]
    ux, uy = AX[0], -AX[1]
    for tag, d, k in (("front", (vx, vy, 0.15), 0.55), ("back", (-vx + 0.5 * ux, -vy + 0.5 * uy, 0.6), 1.0)):
        dd = Vector(d).normalized()
        c = mid + Vector((0, 0, -2.0 if tag == "front" else 0.0))
        co.location = c + dd * dist * k
        co.rotation_euler = (c - co.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(EXTRA, "spt_%s.png" % tag)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    out = []
    try:
        build()
        to_map()
        vx, vy = AY[0], -AY[1]
        ux, uy = AX[0], -AX[1]
        out.append(finish("six_poor_travellers", cam=(vx - 0.45 * ux, vy - 0.45 * uy, 0.4), lens=45, zoom=0.8))
        extra_views("six_poor_travellers")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
