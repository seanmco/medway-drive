# Fort Clarence, Rochester (1808-12): the surviving gun tower of the Chatham Lines' southern defences on the
# Maidstone Road. A four-storey tower of dark red-brown brick on a five-sided plan (a rectangle with a blunt
# salient pointing south-west), round flanking turrets at the four main corners, Portland stone string courses
# at every floor, a stone corbel table carrying the battlemented parapet and turrets that rise a storey
# higher; musket loops in the turrets, stone-framed windows in the faces (now flats), with a low glazed
# barrel roof on the lead flat. Built on the mapped OpenStreetMap outline (tile t_-3_0) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_fort_clarence.py
# (log: tools/blender/fort_clarence.log)
# Modelled in the box builder's frame (x = u, y = -v; LmRochester._fort_clarence: +u = game (0.2833, -0.9590)),
# then turned: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, prism, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "fort_clarence.log")

OX, OZ, Y0 = -2248.99, 932.62, 43.5
# local x (= u) is game (0.2833, -0.9590), i.e. Blender (0.2833, 0.9590)
TURN = math.atan2(0.9590, 0.2833)
CAM = tuple(float(c) for c in os.environ.get("FC_CAM", "1.0,0.75,0.45").split(","))

BRICK, STONE, LEAD, GLASS, DARK, DOOR = "ch_brick_old", "ch_ashlar_lt", "#6b6e70", "glass", "#1b1d1f", "#2b3550"
FRAME = "#e8e6df"

# main body plan in (u, v) from the mapped outline (convex, corners hidden in the turrets)
BODY_UV = [(8.9, -8.8), (8.9, 9.3), (-7.0, 9.3), (-10.55, 1.6), (-10.85, -0.4), (-10.45, -2.3), (-7.0, -8.8)]
BODY = [(u, -v) for u, v in BODY_UV]
# turrets: (u, v) centre, radius
TURRETS = [((9.0, 7.2), 2.0), ((9.0, -6.7), 2.0), ((-5.4, 8.5), 2.0), ((-5.4, -8.1), 2.0)]
TUR = [((u, -v), r) for (u, v), r in TURRETS]

FLOORS = [0.9, 4.0, 7.0, 10.0]          # sill heights of the four storeys
BANDS = [0.85, 3.6, 6.6, 9.6]           # stone string courses
CORBEL = 12.0                           # corbel table under the parapet
PARA0, PARA1, MERL = 12.5, 14.0, 14.7   # parapet foot, parapet top, merlon top
ROOF = 13.2                             # lead flat behind the parapet
TTOP = 16.0                             # turret parapet top (merlons to 16.8)
DOOR_Z = 2.8                            # door sill: game ground at the middle of the +u face, above Y0


def ccw(pts):
    a = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    return pts if a > 0 else list(reversed(pts))


def offset(pts, d):
    """Mitred outward offset of a convex CCW outline."""
    pts = ccw(pts)
    n = len(pts)
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        e0, e1 = (p1 - p0).normalized(), (p2 - p1).normalized()
        n0, n1 = Vector((e0.y, -e0.x)), Vector((e1.y, -e1.x))
        m = (n0 + n1).normalized()
        out.append(tuple(p1 + m * (d / max(m.dot(n0), 0.3))))
    return out


def edges(pts):
    pts = ccw(pts)
    for i in range(len(pts)):
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % len(pts)])
        t = (b - a)
        L = t.length
        t.normalize()
        yield a, b, t, Vector((t.y, -t.x)), L


def in_turret(p, pad=0.3):
    return any((Vector(p) - Vector(c)).length < r + pad for c, r in TUR)


def on_face(key, a, t, nrm, s, z0, w, h, o0, o1):
    """A box lying on a wall face: centred s metres along it from a, standing o0..o1 out of the face."""
    c = a + t * s + nrm * ((o0 + o1) * 0.5)
    return box(key, c.x, c.y, z0, w, o1 - o0, h, rot=math.atan2(t.y, t.x))


def window(a, t, nrm, s, z0, w=1.0, h=1.7):
    on_face(STONE, a, t, nrm, s, z0 - 0.12, w + 0.36, h + 0.36, 0.0, 0.06)      # dressed stone surround
    on_face(GLASS, a, t, nrm, s, z0, w, h, 0.06, 0.09)
    on_face(STONE, a, t, nrm, s, z0 - 0.2, w + 0.5, 0.12, 0.0, 0.14)            # sill


def turret(c, r):
    x, y = c
    cyl(BRICK, x, y, -0.6, CORBEL + 0.6, r, verts=12)
    cyl("ch_greystone", x, y, -0.6, 1.15, r + 0.12, verts=12)                          # plinth to the first band
    for z in BANDS[1:]:
        cyl(STONE, x, y, z, 0.22, r + 0.07, verts=12)
    cyl(STONE, x, y, CORBEL, 0.5, r + 0.28, verts=12, r_top=r + 0.32)          # corbel table
    cyl(BRICK, x, y, CORBEL + 0.5, TTOP - CORBEL - 0.5, r + 0.25, verts=12)
    cyl(STONE, x, y, TTOP - 0.05, 0.12, r + 0.3, verts=12)                     # coping
    # six merlons round the turret top
    for i in range(6):
        a = 2 * math.pi * (i + 0.5) / 6
        box(BRICK, x + math.cos(a) * (r + 0.05), y + math.sin(a) * (r + 0.05), TTOP + 0.05, 0.5, 1.1, 0.75, rot=a)
    # musket loops facing out from the body (three a storey)
    mid = Vector((x, y)) - Vector((sum(p[0] for p in BODY) / len(BODY), sum(p[1] for p in BODY) / len(BODY)))
    base = math.atan2(mid.y, mid.x)
    for z in FLOORS + [13.4]:
        for k in (-0.9, 0.0, 0.9):
            a = base + k
            # deep enough to sit on the 12-sided shaft's flats as well as its corners (flat = 0.966 r)
            rr = r + (0.22 if z > CORBEL else -0.03)
            box(DARK, x + math.cos(a) * rr, y + math.sin(a) * rr, z + 0.2, 0.16, 0.22, 1.0, rot=a)


def build():
    reset()
    # ---------------- body
    prism(BRICK, BODY, -0.6, ROOF)
    prism("ch_greystone", offset(BODY, 0.12), -0.6, 0.55)                    # plinth
    for z in BANDS[1:]:
        prism(STONE, offset(BODY, 0.07), z, z + 0.22)
    prism(LEAD, offset(BODY, -0.4), ROOF, ROOF + 0.05)
    # corbel table and parapet (the parapet steps out 0.25 over the corbels)
    prism(STONE, offset(BODY, 0.1), CORBEL - 0.05, CORBEL + 0.1)
    para = offset(BODY, 0.25)
    for a, b, t, nrm, L in edges(BODY):
        n = int(L / 1.1)
        for i in range(n):
            s = (i + 0.5) * L / n
            p = a + t * s
            if in_turret(p, 0.2):
                continue
            on_face(STONE, a, t, nrm, s, CORBEL + 0.1, 0.35, 0.4, 0.0, 0.3)
    for a, b, t, nrm, L in edges(para):
        mid_z = (PARA0 + PARA1) * 0.5
        beam(BRICK, (a.x, a.y, mid_z), (b.x, b.y, mid_z), 0.55, PARA1 - PARA0)
        beam(STONE, (a.x, a.y, PARA1 + 0.04), (b.x, b.y, PARA1 + 0.04), 0.65, 0.08)
        # merlons, about 1.2 m with 0.8 m embrasures, kept clear of the turrets
        n = int(L / 2.0)
        for i in range(n):
            s = (i + 0.5) * L / n
            p = a + t * s
            if in_turret(p, 0.6):
                continue
            on_face(BRICK, a, t, nrm, s, PARA1 + 0.08, 1.2, MERL - PARA1 - 0.08, -0.275, 0.275)
    for a, b, t, nrm, L in edges(offset(BODY, 0.1)):
        beam(STONE, (a.x, a.y, PARA0 - 0.05), (b.x, b.y, PARA0 - 0.05), 0.4, 0.12)

    # ---------------- turrets
    for c, r in TUR:
        turret(c, r)

    # ---------------- windows on each face, three a floor where the face is clear of the turrets
    for a, b, t, nrm, L in edges(BODY):
        clear = [s for s in [i * 0.25 for i in range(int(L * 4) + 1)] if not in_turret(a + t * s, 0.9)]
        if not clear:
            continue
        s0, s1 = min(clear), max(clear)
        span = s1 - s0
        if span < 2.5:                               # the short faces of the blunt salient stay blind
            continue
        nb = 3 if span > 6.0 else (2 if span > 3.0 else 1)
        ss = [s0 + span * (i + 0.5) / nb for i in range(nb)]
        door_face = abs(nrm.x - 1.0) < 0.05          # +u face (east in the builder frame)
        for z in FLOORS:
            for j, s in enumerate(ss):
                if door_face and j == len(ss) // 2 and z in FLOORS[:2]:
                    if z == FLOORS[1]:
                        # entrance: stone surround and a dark blue door at the game's ground on this face
                        # (LIDAR ground along the +u face is 2.8-3.1 m above Y0; a door at Y0 is buried)
                        on_face(STONE, a, t, nrm, s, DOOR_Z - 0.4, 2.0, 3.6, 0.0, 0.08)
                        on_face(DOOR, a, t, nrm, s, DOOR_Z, 1.3, 2.6, 0.08, 0.12)
                        on_face(GLASS, a, t, nrm, s, DOOR_Z + 2.65, 1.1, 0.5, 0.08, 0.12)
                    continue
                window(a, t, nrm, s, z, 1.0, 1.75 if z < 10 else 1.4)

    # ---------------- glazed barrel roof over the old gun floor, along v
    x0, x1 = -1.5, 6.0
    y0, y1 = -6.5, 6.5
    segs = 8
    rise = 1.6
    verts, faces = [], []
    cx, half = (x0 + x1) / 2, (x1 - x0) / 2
    R = (half * half + rise * rise) / (2 * rise)
    a0 = math.asin(half / R)
    for i in range(segs + 1):
        ang = -a0 + 2 * a0 * i / segs
        xx = cx + R * math.sin(ang)
        zz = ROOF + 0.05 + R * math.cos(ang) - (R - rise)
        verts.append((xx, y0, zz))
        verts.append((xx, y1, zz))
    for i in range(segs):
        b = 2 * i
        faces.append((b, b + 2, b + 3, b + 1))
    poly(GLASS, verts, faces)
    for yy in (y0, y1):
        end = [(cx + R * math.sin(-a0 + 2 * a0 * i / segs), yy, ROOF + 0.05 + R * math.cos(-a0 + 2 * a0 * i / segs) - (R - rise)) for i in range(segs + 1)]
        poly(GLASS, end, [tuple(range(segs + 1)) if yy > 0 else tuple(reversed(range(segs + 1)))])
    # ribs
    for k in range(5):
        yy = y0 + (y1 - y0) * k / 4
        for i in range(segs):
            p = verts[2 * i]
            q = verts[2 * i + 2]
            beam(LEAD, (p[0], yy, p[2] + 0.03), (q[0], yy, q[2] + 0.03), 0.08)
    box(LEAD, cx, 0.0, ROOF, x1 - x0 + 0.3, y1 - y0 + 0.3, 0.25)               # kerb

    # turn the whole model onto the map bearing (vertex data; objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("fort_clarence", cam=CAM, lens=45, zoom=0.95)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
