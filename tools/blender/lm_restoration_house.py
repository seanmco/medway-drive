# Restoration House, Crow Lane, Rochester: the red-brick Tudor/Jacobean mansion (remodelled c.1640, the
# "Artisan Mannerist" front). Long two-storey-and-attic range with gabled wings at both ends, a projecting
# porch bay with a shaped (Dutch) gable over the front door, brick string courses and pilasters, white
# sash windows under gauged-brick heads, a clay-tile roof and tall clustered chimney stacks.
# Built on the mapped OpenStreetMap footprint (data/tiles/t_-2_0.json, walls 10.6 m, top 13 m LIDAR).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_restoration_house.py
# (log: tools/blender/restoration_house.log). Modelled in a local frame lined up with the house (x along
# the Crow Lane front, -y out towards the lane), then turned onto the map: Blender x = game x - OX,
# Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, prism, gable_roof, gable_end, cyl, arch, finish, reset

LOG = os.path.join(kit.HERE, "restoration_house.log")

OX, OZ, Y0 = -1777.11, 414.44, 10.7
AX = Vector((-0.4704, 0.8825)).normalized()      # along the front (game x, z)
AY = Vector((-AX.y, AX.x))                       # back towards the garden (front faces -AY)
FOOT = [(-1778.9, 398.0), (-1762.4, 406.7), (-1775.3, 430.9), (-1790.1, 423.1), (-1787.4, 418.0),
        (-1784.7, 419.4), (-1783.2, 416.6), (-1780.5, 418.0), (-1779.8, 416.7), (-1777.5, 417.9),
        (-1776.3, 415.8), (-1778.4, 414.7), (-1776.4, 410.9), (-1774.0, 412.2), (-1773.1, 410.5),
        (-1775.4, 409.3), (-1774.4, 407.3), (-1781.8, 403.4)]

EAVE = 10.6
WR = 3.4            # wing roof rise
MR = 3.0            # main range roof rise
BRICK, DRESS, PLINTH = "ch_brick_old", "ch_brick_red", "#5a3127"
TILE, FRAME, STONE = "ch_tile", "#ecebe6", "ch_ashlar_lt"
DOOR, POT = "#3b2618", "#a85c3e"


def loc(g):
    d = Vector((g[0] - OX, g[1] - OZ))
    return Vector((d.dot(AX), -d.dot(AY)))


R = [loc(p) for p in FOOT]
if sum(R[i].x * R[(i + 1) % len(R)].y - R[(i + 1) % len(R)].x * R[i].y for i in range(len(R))) < 0:
    R.reverse()
N = len(R)


def offset(r, d):
    out = []
    n = len(r)
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        e1 = (b - a).normalized()
        e2 = (c - b).normalized()
        n1 = Vector((e1.y, -e1.x))
        n2 = Vector((e2.y, -e2.x))
        bis = n1 + n2
        if bis.length < 1e-6:
            bis = n1
        bis.normalize()
        out.append(b + bis * (d / max(0.35, bis.dot(n1))))
    return out


def face(px, py):
    """Nearest point on the footprint outline to (px, py), the wall direction there and its outward normal."""
    p = Vector((px, py))
    best = None
    for i in range(N):
        a, b = R[i], R[(i + 1) % N]
        d = b - a
        L = d.length
        dn = d / L
        t = max(0.0, min(L, (p - a).dot(dn)))
        q = a + dn * t
        dist = (q - p).length
        if best is None or dist < best[0]:
            best = (dist, q, dn)
    _, q, dn = best
    return q, dn, Vector((dn.y, -dn.x))


def on_face(key, px, py, along, out, z0, sx, sy, sz):
    q, d, n = face(px, py)
    p = q + d * along + n * out
    return box(key, p.x, p.y, z0, sx, sy, sz, math.atan2(d.y, d.x))


def win(px, py, z0, w, h, bars=(1, 1), head=True):
    """White-framed sash window just proud of the wall face nearest (px, py), stone sill, gauged-brick head."""
    on_face(FRAME, px, py, 0, 0.03, z0, w, 0.06, h)
    on_face("glass", px, py, 0, 0.07, z0 + 0.08, w - 0.16, 0.02, h - 0.16)
    nx, nz = bars
    for i in range(1, nx + 1):
        on_face(FRAME, px, py, -w / 2 + w * i / (nx + 1), 0.09, z0, 0.05, 0.03, h)
    for i in range(1, nz + 1):
        on_face(FRAME, px, py, 0, 0.09, z0 + h * i / (nz + 1) - 0.03, w, 0.03, 0.06)
    on_face(STONE, px, py, 0, 0.08, z0 - 0.1, w + 0.2, 0.16, 0.1)
    if head:
        on_face(DRESS, px, py, 0, 0.05, z0 + h, w + 0.3, 0.1, 0.3)


def slab(key, profile, cx, y, t):
    """Upright wall slab from a closed (dx, z) outline, centred at cx, from y (front face) to y + t."""
    bm = bmesh.new()
    fr = [bm.verts.new((cx + dx, y, z)) for dx, z in profile]
    bk = [bm.verts.new((cx + dx, y + t, z)) for dx, z in profile]
    bm.faces.new(fr)
    bm.faces.new(list(reversed(bk)))
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([fr[i], fr[j], bk[j], bk[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("slab", bm, key)


def coped_gable(xa, xb, yface, z, rise, inward):
    """Plain gable wall on a face at y (flush with it, `inward` = +1 if the building lies at +y) with brick
    coping along the rakes and kneelers at the feet."""
    yc = yface + inward * 0.15
    gable_end(BRICK, yc, xa, xb, z, rise, t=0.3, axis="y")
    xm = (xa + xb) * 0.5
    for x0 in (xa, xb):
        beam(DRESS, (x0 - 0.05 * (1 if x0 < xm else -1), yc, z + 0.12), (xm, yc, z + rise + 0.22), 0.5, 0.22)
        box(DRESS, x0, yc, z - 0.2, 0.6, 0.55, 0.45)
    box(DRESS, xm, yc, z + rise + 0.1, 0.35, 0.5, 0.5)


def stack(x, y, z0, z1, flues=3):
    """Tall clustered chimney: brick base to z1, oversailing cap, diagonal flue shafts with pots."""
    box(BRICK, x, y, z0, 0.6 * flues + 0.4, 1.3, z1 - z0)
    box(DRESS, x, y, z1, 0.6 * flues + 0.65, 1.55, 0.25)
    for i in range(flues):
        fx = x + (i - (flues - 1) / 2) * 0.62
        box(BRICK, fx, y, z1 + 0.25, 0.45, 0.45, 1.35, math.pi / 4)
        box(DRESS, fx, y, z1 + 1.6, 0.6, 0.6, 0.18, math.pi / 4)
        cyl(POT, fx, y, z1 + 1.78, 0.5, 0.14, 6, 0.11)


def build():
    reset()
    kit.mat("glass", "#26323a")
    # walls on the exact mapped outline (taken a little below ground for the slope of Crow Lane)
    prism(BRICK, R, -0.6, EAVE)
    prism(PLINTH, offset(R, 0.06), -0.6, 0.45)
    for z in (3.85, 7.45):
        prism(DRESS, offset(R, 0.07), z, z + 0.22)               # string courses
    prism(DRESS, offset(R, 0.14), EAVE - 0.3, EAVE - 0.08)       # brick eaves cornice

    # wings (ridge across the front), main range, porch bay and the east block
    LW = (-13.71, -7.56, -9.32, 9.34)
    RW = (7.96, 13.71, -7.40, 9.34)
    for x0, x1, yf, yb in (LW, RW):
        gable_roof(TILE, x0, x1, yf, yb, EAVE, WR, over=0.3, thick=0.15, xover=0.0, axis="y")
        coped_gable(x0, x1, yf, EAVE, WR, 1)
        coped_gable(x0, x1, yb, EAVE, WR, -1)
    gable_roof(TILE, (LW[0] + LW[1]) / 2, (RW[0] + RW[1]) / 2, -1.04, 9.34, EAVE, MR, over=0.3, thick=0.15, xover=0.0)
    gable_roof(TILE, 4.77, 7.96, -4.37, 4.0, EAVE, 2.6, over=0.25, thick=0.15, xover=0.0, axis="y")
    coped_gable(4.77, 7.96, -4.37, EAVE, 2.6, 1)
    gable_roof(TILE, -3.46, 0.84, -1.03, 4.0, EAVE, MR - 0.15, over=0.25, thick=0.15, xover=0.0, axis="y")
    # the porch bay's shaped gable (curved shoulders, segmental top and a finial)
    half = [(2.3, 0.0), (2.3, 0.75), (2.0, 0.9), (1.8, 1.15), (1.72, 1.5), (1.15, 1.5), (1.15, 2.0),
            (0.85, 2.2), (0.65, 2.5), (0.6, 2.85), (0.6, 3.2), (0.8, 3.2)]
    prof = [(dx, EAVE - 0.3 + z) for dx, z in half] + [(0.0, EAVE - 0.3 + 3.85)] + \
           [(-dx, EAVE - 0.3 + z) for dx, z in reversed(half)]
    pq, _, _ = face(-1.31, -1.03)
    slab(BRICK, prof, -1.31, pq.y - 0.08, 0.4)
    box(STONE, -1.31, pq.y + 0.12, EAVE - 0.3 + 3.2, 1.75, 0.55, 0.14)
    box(STONE, -1.31, pq.y + 0.12, EAVE - 0.3 + 3.85, 0.3, 0.3, 0.6)
    for s in (-1, 1):
        box(STONE, -1.31 + s * 2.2, pq.y + 0.12, EAVE - 0.3 + 0.75, 0.35, 0.5, 0.45)

    # brick pilasters framing the wings and the porch bay
    for px, py in ((-13.36, -9.32), (-7.91, -9.32), (8.31, -7.40), (13.36, -7.40),
                   (-3.16, -1.03), (0.54, -1.03), (5.07, -4.37), (7.66, -4.37)):
        on_face(DRESS, px, py, 0, 0.06, 0.45, 0.5, 0.12, EAVE - 0.75)

    # windows: ground, first, second floors
    FL = [(0.9, 2.1), (4.4, 2.3), (7.9, 1.75)]
    for cx, cy, w, bars in ((-10.63, -9.32, 1.7, (2, 1)), (10.84, -7.40, 1.7, (2, 1)), (6.36, -4.37, 1.3, (1, 1)),
                            (-6.46, -0.94, 1.2, (1, 1)), (-4.4, 1.69, 0.9, (1, 1)), (2.03, 1.3, 1.0, (1, 1)),
                            (4.0, -1.32, 0.8, (1, 1))):
        for z0, h in FL:
            win(cx, cy, z0, w, h, bars)
    for z0, h in FL[1:]:
        win(-1.31, -1.03, z0, 1.6, h, (2, 1))
    win(-1.31, -1.03, EAVE + 0.5, 0.8, 1.2, (1, 1), head=False)          # in the shaped gable
    for cx, cy in ((-10.63, -9.32), (10.84, -7.40)):
        win(cx, cy, EAVE + 0.35, 1.0, 1.3, (1, 1), head=False)           # attic lights in the wing gables
    win(6.36, -4.37, EAVE + 0.3, 0.7, 0.9, (1, 0), head=False)
    for z0, h in FL:
        win(-7.56, -5.2, z0, 1.1, h)                                     # inner side of the west wing
        win(7.96, -5.9, z0, 0.9, h)
        for y in (-5.0, 1.0, 6.0):
            win(-13.71, y, z0, 1.2, h)                                   # end walls
            win(13.71, y, z0, 1.2, h)
        for x in (-10.6, -5.6, -1.3, 3.2, 10.8):
            win(x, 9.34, z0, 1.3, h)                                     # garden front
    for z0, h in FL[2:]:
        for x in (-10.63, 10.84):
            win(x, 9.34, EAVE + 0.35, 1.0, 1.3, (1, 1), head=False)

    # front door: stone doorcase with a round-arched head and fanlight
    q, d, n = face(-1.31, -1.03)
    box("glass", q.x, q.y - 0.02, 2.35, 1.2, 0.03, 0.55)
    box(DOOR, q.x, q.y - 0.03, 0.0, 1.2, 0.06, 2.35)
    arch(STONE, q.x, q.y, 2.35, 0.6, 0.82, 0.14, 8)
    for s in (-1, 1):
        box(STONE, q.x + s * 0.71, q.y - 0.07, 0.0, 0.22, 0.14, 2.35)
        box(STONE, q.x + s * 1.0, q.y - 0.1, 0.0, 0.3, 0.2, 3.4)
    box(STONE, q.x, q.y - 0.14, 3.4, 2.4, 0.28, 0.32)

    # chimney stacks
    stack(-10.63, 2.0, 12.5, EAVE + WR + 1.3, 3)
    stack(10.84, 2.5, 12.5, EAVE + WR + 1.3, 3)
    stack(-4.5, 6.6, 10.4, EAVE + MR + 1.4, 3)
    stack(5.0, 6.6, 10.4, EAVE + MR + 1.4, 2)
    stack(-10.63, 8.3, 11.0, EAVE + WR + 0.9, 2)

    # turn the whole house from the local frame onto the map (vertex transform, objects stay unrotated)
    M = Matrix(((AX.x, -AY.x, 0, 0), (-AX.y, AY.y, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(M)
            ob.data.update()
    front = M.to_3x3() @ Vector((0, -1, 0))
    side = M.to_3x3() @ Vector((1, 0, 0))
    if os.environ.get("RH_VIEW") == "front":
        cam, zoom = front * 1.0 + side * 0.2 + Vector((0, 0, 0.2)), 0.7
    else:
        cam, zoom = front * 1.0 - side * 0.55 + Vector((0, 0, 0.5)), 1.0
    return finish("restoration_house", cam=tuple(cam), lens=50, zoom=zoom)


try:
    info = build()
    with open(LOG, "w") as f:
        f.write(info + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
