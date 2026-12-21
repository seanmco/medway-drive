# St Margaret's Church, Rainham High Street (A2): tall battlemented west tower of pale ragstone with an
# octagonal stair turret rising above its parapet at the south-east corner, angle buttresses and two-light
# belfry openings; flint-and-rubble nave and north aisle under two parallel clay-tile roofs, chancel and
# north chapel ending in twin east gables with big traceried windows, stepped buttresses with stone
# set-offs, north porch (towards the A2) and south porch. The churchyard wall is built separately in game.
# Built on the mapped OpenStreetMap outline (tile t_5_2) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_st_margarets_rainham.py
# (log: tools/blender/st_margarets_rainham.log)
# Modelled in the old box builder's kit frame (u = east along the nave, v = south across it), then turned
# onto the outline's bearing: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, gable_roof, gable_end, cyl, finish, reset

LOG = os.path.join(kit.HERE, "st_margarets_rainham.log")

OX, OZ, Y0 = 5483.6, 2984.5, 40.9
AX = Vector((0.990, 0.140)).normalized()          # u in game (x, z)
AY = Vector((-AX.y, AX.x))                        # v in game (x, z)
TURN = math.atan2(-AX.y, AX.x)
CAM = tuple(float(c) for c in os.environ.get("SM_CAM", "-0.75,-1.0,0.42").split(","))

FLINT, TOWER, ASH, TILE = "ch_rag", "ch_greystone", "ch_ashlar_lt", "ch_tile"
GLASS, DOOR, DARK, LEAD = "glass", "#4a3322", "#26231f", "#6e7275"

TU0, TU1, TV0, TV1 = -8.2, 0.0, 8.85, 18.4       # tower plan
TH = 24.4                                          # tower body (parapet 24.4..25.0, merlons to 25.8)


def B(key, u0, u1, v0, v1, z0, z1):
    return box(key, (u0 + u1) / 2, -(v0 + v1) / 2, z0, u1 - u0, v1 - v0, z1 - z0)


def solid(key, pts):
    """Closed six-faced solid from 8 local (u, v, z) corners: bottom 4 then top 4 in the same order."""
    bm = bmesh.new()
    vs = [bm.verts.new((u, -v, z)) for u, v, z in pts]
    for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("solid", bm, key)


def slab(key, face, f, pts, o0, o1):
    """A flat piece on a wall face: `pts` are (along, height) on the face plane at `f` (Blender coords),
    standing o0..o1 out of the wall. face: N, S, E or W (outward normal)."""
    def P(t, z, o):
        if face == "N":
            return (t, f + o, z)
        if face == "S":
            return (t, f - o, z)
        if face == "E":
            return (f + o, t, z)
        return (f - o, t, z)
    bm = bmesh.new()
    a = [bm.verts.new(P(t, z, o0)) for t, z in pts]
    b = [bm.verts.new(P(t, z, o1)) for t, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("slab", bm, key)


def face_of(side, w):
    """Local wall (side, w) -> (Blender face, plane coord, along-mapper). side: N/S walls at v = w, E/W at u = w."""
    if side in ("N", "S"):
        return side, -w, (lambda c: c)
    return side, w, (lambda c: -c)


def pointed(c, z0, w, h, segs=3):
    """Two-centred pointed arch outline (along, height), springing so the apex is at z0 + h."""
    r = 0.8 * w
    rise = math.sqrt(r * r - (r - w / 2) ** 2)
    zs = z0 + max(h - rise, 0.2)
    th = math.acos((r - w / 2) / r)              # angle from the far centre to the apex
    pts = [(c - w / 2, z0), (c + w / 2, z0)]
    cr = c + w / 2 - r                             # centre for the right-hand arc
    for i in range(segs):
        a = th * i / segs
        pts.append((cr + r * math.cos(a), zs + r * math.sin(a)))
    pts.append((c, zs + rise))
    cl = c - w / 2 + r
    for i in range(segs - 1, -1, -1):
        a = math.pi - th * i / segs
        pts.append((cl + r * math.cos(a), zs + r * math.sin(a)))
    return pts, zs, zs + rise


def win(side, w0, c, z0, w, h, lights=2, glaze=GLASS, sill=True):
    """Pointed traceried window: dressed stone surround and hood, glass just proud, stone mullions."""
    fc, f, m = face_of(side, w0)
    def mp(pts):
        return [(m(t), z) for t, z in pts]
    sur, _, _ = pointed(c, z0 - 0.15, w + 0.44, h + 0.38)
    slab(ASH, fc, f, mp(sur), 0.0, 0.07)
    pts, zs, apex = pointed(c, z0, w, h)
    slab(glaze, fc, f, mp(pts), 0.07, 0.09)
    for i in range(1, lights):
        x = c - w / 2 + w * i / lights
        top = apex - 0.1 if abs(x - c) < 0.01 else zs + (apex - zs) * 0.55
        slab(ASH, fc, f, mp([(x - 0.06, z0), (x + 0.06, z0), (x + 0.06, top), (x - 0.06, top)]), 0.07, 0.13)
    if lights > 2:                                  # transom of tracery at the springing
        slab(ASH, fc, f, mp([(c - w / 2, zs - 0.05), (c + w / 2, zs - 0.05), (c + w / 2, zs + 0.05), (c - w / 2, zs + 0.05)]), 0.07, 0.12)
    if sill:
        slab(ASH, fc, f, mp([(c - w / 2 - 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.1), (c - w / 2 - 0.25, z0 - 0.1)]), 0.0, 0.16)


def door(side, w0, c, w, h, out=0.0):
    fc, f, m = face_of(side, w0)
    sur, _, _ = pointed(c, -0.3, w + 0.6, h + 0.6)
    slab(ASH, fc, f, [(m(t), z) for t, z in sur], out, out + 0.08)
    pts, _, _ = pointed(c, -0.3, w, h + 0.3)
    slab(DOOR, fc, f, [(m(t), z) for t, z in pts], out + 0.08, out + 0.11)


def slit(side, w0, c, z0, w=0.22, h=1.0):
    fc, f, m = face_of(side, w0)
    slab(ASH, fc, f, [(m(c - w / 2 - 0.12), z0 - 0.12), (m(c + w / 2 + 0.12), z0 - 0.12), (m(c + w / 2 + 0.12), z0 + h + 0.12), (m(c - w / 2 - 0.12), z0 + h + 0.12)], 0.0, 0.04)
    slab(DARK, fc, f, [(m(c - w / 2), z0), (m(c + w / 2), z0), (m(c + w / 2), z0 + h), (m(c - w / 2), z0 + h)], 0.04, 0.06)


def hall(u0, u1, v0, v1, eave, rise, wm=FLINT, xover=0.15):
    """Church range: walls from below ground to the eaves, gable walls at both ends, tiled roof along u."""
    B(wm, u0, u1, v0, v1, -1.2, eave)
    for x in (u0 + 0.16, u1 - 0.16):
        gable_end(wm, x, -v1, -v0, eave, rise - 0.12, t=0.32)
    gable_roof(TILE, u0, u1, -v1, -v0, eave, rise, over=0.35, xover=xover)
    B(ASH, u0 - 0.05, u1 + 0.05, v0 - 0.08, v1 + 0.08, eave - 0.25, eave - 0.05)       # eaves course
    B(ASH, u0 - 0.07, u1 + 0.07, v0 - 0.1, v1 + 0.1, -1.2, 0.45)                       # plinth course


def coping(u, v0, v1, eave, rise, finial=True):
    """Stone coping up both slopes of a gable at u, with a cross on the apex."""
    vm = (v0 + v1) / 2
    k = rise / (vm - v0)
    for va in (v0 - 0.15, v1 + 0.15):
        za = eave - 0.15 * k + 0.12
        beam(ASH, (u, -va, za), (u, -vm, eave + rise + 0.12), 0.5, 0.26)
    if finial:
        B(ASH, u - 0.2, u + 0.2, vm - 0.2, vm + 0.2, eave + rise, eave + rise + 0.45)
        B(ASH, u - 0.07, u + 0.07, vm - 0.07, vm + 0.07, eave + rise + 0.45, eave + rise + 1.25)
        B(ASH, u - 0.07, u + 0.07, vm - 0.3, vm + 0.3, eave + rise + 0.85, eave + rise + 1.0)


def coping_v(v, u0, u1, eave, rise, finial=True):
    """The same for a porch gable facing along v (gable spans u0..u1 at v)."""
    um = (u0 + u1) / 2
    k = rise / (um - u0)
    for ua in (u0 - 0.15, u1 + 0.15):
        za = eave - 0.15 * k + 0.1
        beam(ASH, (ua, -v, za), (um, -v, eave + rise + 0.1), 0.4, 0.22)
    if finial:
        B(ASH, um - 0.06, um + 0.06, v - 0.06, v + 0.06, eave + rise, eave + rise + 0.85)
        B(ASH, um - 0.25, um + 0.25, v - 0.06, v + 0.06, eave + rise + 0.5, eave + rise + 0.62)


def buttress(u, v, du, dv, h, wm=FLINT, w=0.85, d=1.0, stages=2):
    """Stepped buttress on a wall face at (u, v), outward (du, dv); sloping stone-capped set-offs."""
    o = Vector((du, dv))
    l = Vector((-dv, du))
    p = Vector((u, v))
    for i in range(stages):
        dep = d * (1.0 - 0.45 * i / max(stages - 1, 1))
        z0 = -1.2 if i == 0 else h * i / stages
        z1 = h * (i + 1) / stages
        sl = min(dep * 0.9, 0.7)
        a, b = p - l * w / 2, p + l * w / 2
        c, e = b + o * dep, a + o * dep
        solid(wm, [(a.x, a.y, z0), (b.x, b.y, z0), (c.x, c.y, z0), (e.x, e.y, z0),
                   (a.x, a.y, z1 + sl), (b.x, b.y, z1 + sl), (c.x, c.y, z1), (e.x, e.y, z1)])
        a2, b2 = p - l * (w / 2 + 0.04), p + l * (w / 2 + 0.04)
        c2, e2 = b2 + o * (dep + 0.06), a2 + o * (dep + 0.06)
        solid(ASH, [(a2.x, a2.y, z1 + sl - 0.02), (b2.x, b2.y, z1 + sl - 0.02), (c2.x, c2.y, z1 - 0.06), (e2.x, e2.y, z1 - 0.06),
                    (a2.x, a2.y, z1 + sl + 0.1), (b2.x, b2.y, z1 + sl + 0.1), (c2.x, c2.y, z1 + 0.06), (e2.x, e2.y, z1 + 0.06)])


def merlons(u0, v0, u1, v1, z, n, key=TOWER, ends=True, w=0.8, d=0.45, h=0.8):
    for i in range(n):
        if not ends and i in (0, n - 1):
            continue
        t = i / (n - 1)
        u, v = u0 + (u1 - u0) * t, v0 + (v1 - v0) * t
        if u0 == u1:
            B(key, u - d / 2, u + d / 2, v - w / 2, v + w / 2, z, z + h)
        else:
            B(key, u - w / 2, u + w / 2, v - d / 2, v + d / 2, z, z + h)
        B(ASH, u - (w / 2 + 0.04 if u0 != u1 else d / 2 + 0.04), u + (w / 2 + 0.04 if u0 != u1 else d / 2 + 0.04),
          v - (d / 2 + 0.04 if u0 != u1 else w / 2 + 0.04), v + (d / 2 + 0.04 if u0 != u1 else w / 2 + 0.04), z + h, z + h + 0.1)


def build():
    reset()
    kit.mat(GLASS, "#2a323a")                                 # preview colour only; the game swaps in its glass
    # ---------------- nave, north aisle, chancel, north chapel (old builder's plan)
    hall(0.0, 23.6, 0.0, 8.9, 6.3, 4.4)                       # north aisle
    hall(0.0, 23.6, 8.9, 18.4, 7.0, 5.2)                      # nave
    hall(23.6, 35.7, 1.4, 8.6, 5.8, 3.9, xover=0.05)          # north chapel
    hall(23.6, 35.7, 8.6, 15.7, 6.0, 4.1, xover=0.05)         # chancel
    coping(35.62, 1.4, 8.6, 5.8, 3.9)
    coping(35.62, 8.6, 15.7, 6.0, 4.1)
    # windows
    win("N", 0.0, 4.5, 2.0, 1.9, 3.2)
    for u in (16.25, 20.75):
        win("N", 0.0, u, 2.0, 1.9, 3.2)
    for u in (27.1, 32.4):
        win("N", 1.4, u, 1.8, 1.7, 2.8)
    for u in (11.67, 16.0, 20.33):
        win("S", 18.4, u, 2.0, 2.0, 3.4)
    for u in (27.1, 32.4):
        win("S", 15.7, u, 1.8, 1.7, 2.8)
    door("S", 15.7, 24.7, 0.9, 2.1)                            # priest's door
    win("E", 35.7, 5.0, 1.9, 3.0, 4.4, lights=3)              # the twin east windows
    win("E", 35.7, 12.15, 1.9, 3.2, 4.7, lights=3)
    win("W", 0.0, 4.45, 2.2, 1.8, 3.2)                         # aisle west window
    # buttresses
    for u in (0.55, 7.8, 18.5, 23.15):
        buttress(u, 0.0, 0.0, -1.0, 4.8)
    for u in (29.75, 35.2):
        buttress(u, 1.4, 0.0, -1.0, 4.4)
    for u in (9.4, 13.9, 18.2, 22.8):
        buttress(u, 18.4, 0.0, 1.0, 5.0)
    for u in (29.75, 35.2):
        buttress(u, 15.7, 0.0, 1.0, 4.4)
    for v in (1.85, 8.6, 15.25):
        buttress(35.7, v, 1.0, 0.0, 4.6)

    # ---------------- north porch (towards the A2) and south porch
    B(FLINT, 9.0, 13.0, -3.4, 0.0, -1.2, 2.8)
    gable_end(FLINT, -(-3.4) - 0.16, 9.0, 13.0, 2.8, 1.9, t=0.32, axis="y")
    gable_roof(TILE, 9.0, 13.0, 0.0, 3.4, 2.8, 2.0, over=0.3, xover=0.05, axis="y")
    coping_v(-3.42, 9.0, 13.0, 2.8, 2.0)
    door("N", -3.4, 11.0, 1.4, 2.4)
    B(ASH, 8.95, 13.05, -3.45, 0.0, -1.2, 0.4)
    B(FLINT, 3.6, 7.6, 18.4, 21.8, -1.2, 2.8)
    gable_end(FLINT, -21.8 + 0.16, 3.6, 7.6, 2.8, 1.9, t=0.32, axis="y")
    gable_roof(TILE, 3.6, 7.6, -21.8, -18.4, 2.8, 2.0, over=0.3, xover=0.05, axis="y")
    coping_v(21.82, 3.6, 7.6, 2.8, 2.0)
    door("S", 21.8, 5.6, 1.5, 2.4)
    B(ASH, 3.55, 7.65, 18.4, 21.85, -1.2, 0.4)
    for u in (3.6, 7.6):
        buttress(u - 0.0, 21.8, 0.0, 1.0, 2.2, w=0.5, d=0.6, stages=1)
    for u in (9.0, 13.0):
        buttress(u, -3.4, 0.0, -1.0, 2.2, w=0.5, d=0.6, stages=1)

    # ---------------- west tower
    B(TOWER, TU0, TU1, TV0, TV1, -1.2, TH)
    B(TOWER, TU0 - 0.25, TU1 + 0.05, TV0 - 0.25, TV1 + 0.25, -1.2, 0.9)          # plinth
    B(ASH, TU0 - 0.3, TU1 + 0.05, TV0 - 0.3, TV1 + 0.3, 0.9, 1.1)
    for z in (10.3, 17.6):                                                      # string courses
        B(ASH, TU0 - 0.12, TU1 + 0.12, TV0 - 0.12, TV1 + 0.12, z, z + 0.25)
    B(ASH, TU0 - 0.18, TU1 + 0.18, TV0 - 0.18, TV1 + 0.18, TH - 0.3, TH)         # corbel course
    for (a, b, c, d) in ((TU0 - 0.1, TU1 + 0.1, TV0 - 0.1, TV0 + 0.35), (TU0 - 0.1, TU1 + 0.1, TV1 - 0.35, TV1 + 0.1),
                         (TU0 - 0.1, TU0 + 0.35, TV0 + 0.35, TV1 - 0.35), (TU1 - 0.35, TU1 + 0.1, TV0 + 0.35, TV1 - 0.35)):
        B(TOWER, a, b, c, d, TH, TH + 0.6)                                       # parapet
    B(LEAD, TU0 + 0.3, TU1 - 0.3, TV0 + 0.3, TV1 - 0.3, TH, TH + 0.05)
    zc = TH + 0.6
    merlons(TU0 + 0.3, TV0 + 0.12, TU1 - 0.3, TV0 + 0.12, zc, 6)
    merlons(TU0 + 0.3, TV1 - 0.12, TU1 - 0.3, TV1 - 0.12, zc, 6)
    merlons(TU0 + 0.12, TV0 + 0.3, TU0 + 0.12, TV1 - 0.3, zc, 7, ends=False)
    merlons(TU1 - 0.12, TV0 + 0.3, TU1 - 0.12, TV1 - 0.3, zc, 7, ends=False)
    # angle buttresses at the two west corners, three stages up to the second string course
    for (u, v, du, dv) in ((TU0, 9.75, -1.0, 0.0), (TU0, 17.5, -1.0, 0.0), (-7.3, TV0, 0.0, -1.0), (-7.3, TV1, 0.0, 1.0)):
        buttress(u, v, du, dv, 15.5, wm=TOWER, w=1.1, d=1.4, stages=3)
    # east-corner clasping strips on the north face (the south-east corner has the turret)
    buttress(-0.6, TV0, 0.0, -1.0, 15.5, wm=TOWER, w=1.1, d=0.9, stages=3)
    # west door and great west window
    door("W", TU0, 13.6, 1.8, 3.2)
    B(ASH, TU0 - 0.12, TU0, 11.9, 15.3, 3.6, 3.75)                               # label over the door
    win("W", TU0, 13.6, 5.4, 2.3, 4.2, lights=3)
    # small middle-stage lights and the two-light belfry openings on every face
    win("W", TU0, 13.6, 12.6, 0.7, 2.0, lights=1)
    win("N", TV0, -4.1, 12.6, 0.7, 2.0, lights=1)
    win("S", TV1, -4.6, 12.6, 0.7, 2.0, lights=1)
    win("N", TV0, -4.1, 5.0, 0.6, 1.7, lights=1)
    for side, w0, c in (("W", TU0, 13.6), ("E", TU1, 13.6), ("N", TV0, -4.1), ("S", TV1, -4.6)):
        win(side, w0, c, 19.0, 1.7, 3.6, lights=2, glaze=DARK)
    # stair turret at the south-east corner, rising above the parapet
    tu, tv, tr = -0.9, 17.5, 1.4
    cyl(TOWER, tu, -tv, -1.2, TH + 3.0 + 1.2, tr, verts=8)
    for z in (10.3, 17.6):
        cyl(ASH, tu, -tv, z, 0.25, tr + 0.12, verts=8)
    cyl(ASH, tu, -tv, TH + 2.7, 0.3, tr + 0.15, verts=8)
    cyl(LEAD, tu, -tv, TH + 3.0, 0.05, tr - 0.2, verts=8)
    for i in range(4):
        a = math.radians(22.5 + 90 * i)
        mx, my = tu + math.cos(a) * (tr - 0.22), -tv + math.sin(a) * (tr - 0.22)
        box(TOWER, mx, my, TH + 3.0, 0.42, 0.62, 0.75, rot=a)
        box(ASH, mx, my, TH + 3.75, 0.5, 0.7, 0.1, rot=a)
    for z in (3.0, 8.0, 13.5, 21.5, TH + 1.2):                                   # stair slits
        a = math.radians(-67.5)
        box(DARK, tu + math.cos(a) * (tr * 0.924 + 0.01), -tv + math.sin(a) * (tr * 0.924 + 0.01), z, 0.05, 0.22, 0.9, rot=a)
    # flagstaff on the tower roof
    cyl("#e8e8e4", (TU0 + TU1) / 2 - 1.0, -(TV0 + TV1) / 2, TH, 6.0, 0.07, verts=6)

    # turn the whole model onto the mapped outline's bearing (vertex data, objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("st_margarets_rainham", cam=CAM, lens=45, zoom=0.92)


def game(u, v):
    p = Vector((OX, OZ)) + AX * u + AY * v
    return "%.1f, %.1f" % (p.x, p.y)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
        foot = [(23.6, 0.0), (13.3, 0.0), (13.3, -3.5), (8.7, -3.5), (8.7, 0.0), (0.0, 0.0), (0.0, 8.9), (-8.2, 8.85),
                (-8.2, 18.4), (3.3, 18.4), (3.3, 21.9), (7.9, 21.9), (7.9, 18.4), (23.6, 18.4), (23.6, 15.7),
                (35.7, 15.7), (35.7, 1.4), (23.6, 1.5)]
        out.append("foot: [" + ", ".join(game(u, v) for u, v in foot) + "]")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
