# St Nicholas, Rochester (consecrated 1423, largely rebuilt 1624), the parish church beside the cathedral:
# Kentish ragstone rubble with pale dressed-stone quoins and Perpendicular tracery; a low battlemented tower at
# the north-west corner under a small white lead-domed cupola and vane; nave under a steep tiled roof with a
# coped west gable and cross; north and south aisles with low lead roofs behind plain coped parapets; a lower,
# wide tiled chancel at the east end; buttresses with stone set-offs along the aisles.
# Built on the mapped OpenStreetMap outline (tile t_-2_0, "St Nicholas") for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_st_nicholas_rochester.py
# (log: tools/blender/st_nicholas_rochester.log; env SN_CAM="x,y,z" for another preview direction)
# Modelled in the old box builder's kit frame (u = west along the nave, v = north across it), then turned onto
# the outline's bearing: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, gable_roof, gable_end, cyl, finish, reset

LOG = os.path.join(kit.HERE, "st_nicholas_rochester.log")

OX, OZ, Y0 = -1844.37, 65.92, 7.2
AX = Vector((-0.6436, -0.7654)).normalized()      # u in game (x, z): towards the west front on College Yard
AY = Vector((-AX.y, AX.x))                        # v in game (x, z): towards the north (tower) side
TURN = math.atan2(-AX.y, AX.x)
CAM = tuple(float(c) for c in os.environ.get("SN_CAM", "-1.0,0.05,0.5").split(","))

RAG, ASH, TILE = "ch_rag", "ch_ashlar_lt", "ch_tile"
GLASS, DOOR, DARK, LEAD, WHITE = "glass", "#4a3322", "#26231f", "#6e7275", "#e9e7e0"

UW, UE, UC = 14.72, -8.1, -14.7          # west front, east end of nave/aisles, chancel east wall
VS, VN = -10.43, 10.42                   # south and north aisle outer walls
NV0, NV1 = -4.7, 5.5                     # nave (arcade) lines
CV0, CV1 = -7.2, 6.9                     # chancel walls
AE = 7.4                                 # aisle wall top (flat lead roofs), parapets to 8.15
NE, NR = 8.3, 3.5                       # nave eaves and rise (ridge 11.8 = mapped roof height)
CE, CR = 7.0, 3.0                        # chancel eaves and rise
TU0, TU1, TV0, TV1 = 9.1, UW, 4.8, VN    # tower plan (north-west corner of the outline)
TH = 14.5                                # tower body; parapet to 15.1, merlons to 15.8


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
    standing o0..o1 out of the wall. face: N (-v side), S (+v side), E (+u side), W (-u side)."""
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
    """Local wall (side, w) -> (Blender face, plane coord, along-mapper). N/S walls at v = w (along = u),
    E/W walls at u = w (along = v)."""
    if side in ("N", "S"):
        return side, -w, (lambda c: c)
    return side, w, (lambda c: -c)


def pointed(c, z0, w, h, segs=3, r_k=0.8):
    """Two-centred pointed arch outline (along, height), apex at z0 + h. r_k < 0.6 gives a flatter
    four-centred-looking Perpendicular head."""
    r = r_k * w
    rise = math.sqrt(r * r - (r - w / 2) ** 2)
    zs = z0 + max(h - rise, 0.2)
    th = math.acos((r - w / 2) / r)
    pts = [(c - w / 2, z0), (c + w / 2, z0)]
    cr = c + w / 2 - r
    for i in range(segs):
        a = th * i / segs
        pts.append((cr + r * math.cos(a), zs + r * math.sin(a)))
    pts.append((c, zs + rise))
    cl = c - w / 2 + r
    for i in range(segs - 1, -1, -1):
        a = math.pi - th * i / segs
        pts.append((cl + r * math.cos(a), zs + r * math.sin(a)))
    return pts, zs, zs + rise


def win(side, w0, c, z0, w, h, lights=2, glaze=GLASS, sill=True, segs=3, hood=True, transom=False):
    """Perpendicular window: dressed stone surround, glass just proud, mullions rising into the head,
    a hood mould over the arch."""
    fc, f, m = face_of(side, w0)

    def mp(pts):
        return [(m(t), z) for t, z in pts]
    sur, _, sapex = pointed(c, z0 - 0.15, w + 0.44, h + 0.38, segs)
    slab(ASH, fc, f, mp(sur), 0.0, 0.07)
    pts, zs, apex = pointed(c, z0, w, h, segs)
    slab(glaze, fc, f, mp(pts), 0.07, 0.09)
    for i in range(1, lights):
        x = c - w / 2 + w * i / lights
        top = apex - 0.1 if abs(x - c) < 0.01 else zs + (apex - zs) * 0.7
        slab(ASH, fc, f, mp([(x - 0.06, z0), (x + 0.06, z0), (x + 0.06, top), (x - 0.06, top)]), 0.07, 0.13)
    if transom or lights > 2:
        zt = zs - 0.05 if not transom else z0 + (zs - z0) * 0.5
        slab(ASH, fc, f, mp([(c - w / 2, zt), (c + w / 2, zt), (c + w / 2, zt + 0.1), (c - w / 2, zt + 0.1)]), 0.07, 0.12)
    if lights > 2:
        zt = zs - 0.05
        slab(ASH, fc, f, mp([(c - w / 2, zt), (c + w / 2, zt), (c + w / 2, zt + 0.1), (c - w / 2, zt + 0.1)]), 0.07, 0.12)
    if hood:
        hz = sapex + 0.02
        slab(ASH, fc, f, mp([(c - w / 2 - 0.38, zs - 0.12), (c - w / 2 - 0.22, zs - 0.12),
                             (c - w / 2 - 0.22, zs + 0.02), (c, hz), (c + w / 2 + 0.22, zs + 0.02),
                             (c + w / 2 + 0.22, zs - 0.12), (c + w / 2 + 0.38, zs - 0.12), (c + w / 2 + 0.38, zs + 0.1),
                             (c, hz + 0.14), (c - w / 2 - 0.38, zs + 0.1)]), 0.0, 0.12)
    if sill:
        slab(ASH, fc, f, mp([(c - w / 2 - 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.1),
                             (c - w / 2 - 0.25, z0 - 0.1)]), 0.0, 0.16)


def door(side, w0, c, w, h, out=0.0):
    fc, f, m = face_of(side, w0)
    sur, _, _ = pointed(c, -0.3, w + 0.6, h + 0.6, r_k=0.55)
    slab(ASH, fc, f, [(m(t), z) for t, z in sur], out, out + 0.1)
    pts, _, _ = pointed(c, -0.3, w, h + 0.3, r_k=0.55)
    slab(DOOR, fc, f, [(m(t), z) for t, z in pts], out + 0.1, out + 0.13)


def coping(u, v0, v1, eave, rise, finial=True):
    """Stone coping up both slopes of a gable at u (gable spans v0..v1), with a cross on the apex."""
    vm = (v0 + v1) / 2
    k = rise / (vm - v0)
    for va in (v0 - 0.15, v1 + 0.15):
        za = eave - 0.15 * k + 0.12
        beam(ASH, (u, -va, za), (u, -vm, eave + rise + 0.12), 0.5, 0.26)
    for va in (v0, v1):                                                   # kneelers
        B(ASH, u - 0.25, u + 0.25, va - 0.25, va + 0.25, eave - 0.3, eave + 0.2)
    if finial:
        B(ASH, u - 0.2, u + 0.2, vm - 0.2, vm + 0.2, eave + rise, eave + rise + 0.45)
        B(ASH, u - 0.07, u + 0.07, vm - 0.07, vm + 0.07, eave + rise + 0.45, eave + rise + 1.35)
        B(ASH, u - 0.07, u + 0.07, vm - 0.32, vm + 0.32, eave + rise + 0.95, eave + rise + 1.1)


def buttress(u, v, du, dv, h, wm=RAG, w=0.8, d=0.9, stages=2):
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


def merlons(u0, v0, u1, v1, z, n, key=RAG, ends=True, w=0.8, d=0.45, h=0.75):
    for i in range(n):
        if not ends and i in (0, n - 1):
            continue
        t = i / (n - 1)
        u, v = u0 + (u1 - u0) * t, v0 + (v1 - v0) * t
        if u0 == u1:
            B(key, u - d / 2, u + d / 2, v - w / 2, v + w / 2, z, z + h)
            B(ASH, u - d / 2 - 0.04, u + d / 2 + 0.04, v - w / 2 - 0.04, v + w / 2 + 0.04, z + h, z + h + 0.1)
        else:
            B(key, u - w / 2, u + w / 2, v - d / 2, v + d / 2, z, z + h)
            B(ASH, u - w / 2 - 0.04, u + w / 2 + 0.04, v - d / 2 - 0.04, v + d / 2 + 0.04, z + h, z + h + 0.1)


def parapet(u0, v0, u1, v1, z=AE, ph=0.65, t=0.35):
    """A plain parapet along one axis-aligned wall top (on the wall line, inside), with a stone coping."""
    if v0 == v1:
        s = 1.0 if v0 > 0 else -1.0
        vi = v0 - s * t / 2
        B(RAG, u0, u1, vi - t / 2, vi + t / 2, z, z + ph)
        B(ASH, u0 - 0.05, u1 + 0.05, vi - t / 2 - 0.07, vi + t / 2 + 0.07, z + ph, z + ph + 0.12)
    else:
        s = 1.0 if u0 > 0 else -1.0
        ui = u0 - s * t / 2
        B(RAG, ui - t / 2, ui + t / 2, v0, v1, z, z + ph)
        B(ASH, ui - t / 2 - 0.07, ui + t / 2 + 0.07, v0 - 0.05, v1 + 0.05, z + ph, z + ph + 0.12)


def quoins(u, v, h, su, sv, step=0.6):
    """Alternating dressed-stone quoins on an outside corner at (u, v); su, sv = outward signs."""
    z = 0.9
    i = 0
    while z + 0.3 < h:
        L = 0.55 if i % 2 == 0 else 0.3
        u0, u1 = (u - L, u + 0.04) if su > 0 else (u - 0.04, u + L)
        v0, v1 = (v - L, v + 0.04) if sv > 0 else (v - 0.04, v + L)
        B(ASH, u0, u1, v0, v1, z, z + 0.3)
        z += step
        i += 1


def build():
    reset()
    kit.mat(GLASS, "#2a323a")                                 # preview colour only; the game swaps in its glass

    # ---------------- nave and aisles: one ragstone block, flat lead aisle roofs behind parapets
    B(RAG, UE, UW, VS, VN, -1.2, AE)
    B(ASH, UE - 0.08, UW + 0.08, VS - 0.1, VN + 0.1, -1.2, 0.8)                       # plinth course
    B(ASH, UE - 0.05, UW + 0.05, VS - 0.06, VN + 0.06, AE - 0.3, AE - 0.1)            # string under the parapet
    # low lead lean-to roofs over the aisles, rising from behind the parapets to the nave wall
    for (u0, u1, vo, vi) in ((UE + 0.3, UW - 0.3, VS + 0.32, NV0), (UE + 0.3, TU0, VN - 0.32, NV1)):
        lo, hi = AE + 0.12, NE - 0.08
        solid(LEAD, [(u0, vo, AE), (u1, vo, AE), (u1, vi, AE), (u0, vi, AE),
                     (u0, vo, lo), (u1, vo, lo), (u1, vi, hi), (u0, vi, hi)])
    parapet(UE, VS, UW, VS)                                                           # south aisle
    parapet(UE, VN, TU0, VN)                                                          # north aisle (to the tower)
    parapet(UW, VS, UW, NV0)                                                          # south aisle west end
    parapet(UE, VS, UE, CV0)                                                          # aisle east ends beside the chancel
    parapet(UE, CV1, UE, VN)
    # nave: short wall over the arcades, steep tiled roof, coped west gable with a cross
    B(RAG, UE, UW, NV0, NV1, AE, NE)
    gable_end(RAG, UW - 0.16, -NV1, -NV0, NE, NR - 0.12, t=0.32)
    gable_end(RAG, UE + 0.16, -NV1, -NV0, NE, NR - 0.12, t=0.32)
    gable_roof(TILE, UE, UW, -NV1, -NV0, NE, NR, over=0.3, xover=0.05)
    coping(UW - 0.05, NV0, NV1, NE, NR)
    coping(UE + 0.05, NV0, NV1, NE, NR, finial=False)

    # ---------------- chancel: lower and wide, tiled, coped east gable with a cross
    B(RAG, UC, UE, CV0, CV1, -1.2, CE)
    B(ASH, UC - 0.08, UE, CV0 - 0.1, CV1 + 0.1, -1.2, 0.8)
    B(ASH, UC - 0.05, UE, CV0 - 0.06, CV1 + 0.06, CE - 0.25, CE - 0.05)
    gable_end(RAG, UC + 0.16, -CV1, -CV0, CE, CR - 0.12, t=0.32)
    gable_roof(TILE, UC, UE, -CV1, -CV0, CE, CR, over=0.3, xover=0.05)
    coping(UC + 0.05, CV0, CV1, CE, CR)

    # ---------------- quoins at the outside corners
    quoins(UW, VS, AE, 1, -1)
    quoins(UE, VS, AE, -1, -1)
    quoins(UE, VN, AE, -1, 1)
    quoins(UC, CV0, CE, -1, -1)
    quoins(UC, CV1, CE, -1, 1)

    # ---------------- windows and doors (Perpendicular, three- and four-light)
    for u in (-4.6, 0.4, 5.4):                                                        # south aisle
        win("N", VS, u, 2.3, 2.2, 3.7, lights=3)
    door("N", VS, 10.9, 1.4, 2.4)                                                     # south door
    win("N", VS, 10.9, 4.3, 1.4, 1.9, lights=2, sill=True)
    for u in (-4.4, 0.4, 5.0):                                                        # north aisle
        win("S", VN, u, 2.3, 2.2, 3.7, lights=3)
    win("E", UW, 0.4, 3.3, 3.6, 5.2, lights=5, transom=True)                          # five-light west window
    door("E", UW, 0.4, 1.6, 2.3)                                                      # west door
    win("E", UW, -7.55, 2.4, 2.4, 3.6, lights=3)                                      # south aisle west window
    win("W", UC, -0.15, 2.0, 3.4, 4.4, lights=5, transom=True)                        # five-light east window
    for u in (-11.4,):
        win("N", CV0, u, 2.4, 1.8, 3.0, lights=2)
        win("S", CV1, u, 2.4, 1.8, 3.0, lights=2)
    win("W", UE, -8.8, 2.4, 1.4, 2.8, lights=2)                                       # aisle east windows
    win("W", UE, 8.65, 2.4, 1.4, 2.8, lights=2)

    # ---------------- buttresses
    for u in (-7.4, -2.1, 2.9, 7.9):
        buttress(u, VS, 0.0, -1.0, 6.4)
    buttress(UW - 0.45, VS, 0.0, -1.0, 6.4)
    buttress(UW, VS + 0.45, 1.0, 0.0, 6.4)
    buttress(UW, NV0 - 0.5, 1.0, 0.0, 6.4, w=0.7)
    for u in (-7.4, -2.0, 2.7):
        buttress(u, VN, 0.0, 1.0, 6.4)
    buttress(UC, CV0 + 0.45, -1.0, 0.0, 5.6, w=0.7)
    buttress(UC, CV1 - 0.45, -1.0, 0.0, 5.6, w=0.7)

    # ---------------- tower (north-west corner), battlemented, with a white cupola
    B(RAG, TU0, TU1, TV0, TV1, -1.2, TH)
    B(ASH, TU0 - 0.1, TU1 + 0.1, TV0 - 0.1, TV1 + 0.1, -1.2, 0.85)
    for z in (AE - 0.3, 10.0):                                                        # string courses
        B(ASH, TU0 - 0.1, TU1 + 0.1, TV0 - 0.1, TV1 + 0.1, z, z + 0.22)
    B(ASH, TU0 - 0.16, TU1 + 0.16, TV0 - 0.16, TV1 + 0.16, TH - 0.3, TH)              # corbel course
    for (a, b, c, d) in ((TU0 - 0.08, TU1 + 0.08, TV0 - 0.08, TV0 + 0.35), (TU0 - 0.08, TU1 + 0.08, TV1 - 0.35, TV1 + 0.08),
                         (TU0 - 0.08, TU0 + 0.35, TV0 + 0.35, TV1 - 0.35), (TU1 - 0.35, TU1 + 0.08, TV0 + 0.35, TV1 - 0.35)):
        B(RAG, a, b, c, d, TH, TH + 0.6)                                              # parapet
    B(LEAD, TU0 + 0.3, TU1 - 0.3, TV0 + 0.3, TV1 - 0.3, TH, TH + 0.05)
    zc = TH + 0.6
    merlons(TU0 + 0.3, TV0 + 0.12, TU1 - 0.3, TV0 + 0.12, zc, 5)
    merlons(TU0 + 0.3, TV1 - 0.12, TU1 - 0.3, TV1 - 0.12, zc, 5)
    merlons(TU0 + 0.12, TV0 + 0.3, TU0 + 0.12, TV1 - 0.3, zc, 5, ends=False)
    merlons(TU1 - 0.12, TV0 + 0.3, TU1 - 0.12, TV1 - 0.3, zc, 5, ends=False)
    quoins(TU1, TV1, TH - 0.3, 1, 1)
    # angle buttresses at the outer (north-west) corner, three stages to the upper string
    buttress(TU1, TV1 - 0.5, 1.0, 0.0, 9.6, w=0.9, d=0.9, stages=3)
    buttress(TU1 - 0.5, TV1, 0.0, 1.0, 9.6, w=0.9, d=0.9, stages=3)
    buttress(TU0 + 0.5, TV1, 0.0, 1.0, 6.4, w=0.8, d=0.8, stages=2)
    # openings: lancets in the lower stages, louvred two-light belfry openings on every face
    win("E", TU1, (TV0 + TV1) / 2 - 0.4, 3.0, 1.0, 2.4, lights=1)
    door("E", TU1, (TV0 + TV1) / 2 - 0.4, 1.1, 2.0, out=0.05)                         # 15th-c. tower west doorway
    win("S", TV1, (TU0 + TU1) / 2 - 0.4, 3.0, 1.0, 2.4, lights=1)
    win("E", TU1, (TV0 + TV1) / 2, 8.2, 0.7, 1.4, lights=1, hood=False)
    win("S", TV1, (TU0 + TU1) / 2, 8.2, 0.7, 1.4, lights=1, hood=False)
    tc_u, tc_v = (TU0 + TU1) / 2, (TV0 + TV1) / 2
    for side, w0, c in (("E", TU1, tc_v), ("W", TU0, tc_v), ("N", TV0, tc_u), ("S", TV1, tc_u)):
        win(side, w0, c, 10.7, 1.5, 2.6, lights=2, glaze=DARK)
    # clock-less tower: cupola on the roof - octagonal white lantern, lead dome, ball, vane
    zb = TH + 0.05
    cyl(WHITE, tc_u, -tc_v, zb, 0.35, 1.25, verts=8)
    for i in range(8):
        a = math.pi * 2 * i / 8 + math.pi / 8
        cyl(WHITE, tc_u + math.cos(a) * 0.95, -tc_v + math.sin(a) * 0.95, zb + 0.35, 1.3, 0.09, verts=6)
    cyl(DARK, tc_u, -tc_v, zb + 0.35, 1.3, 0.75, verts=8)                            # dark interior of the lantern
    cyl(WHITE, tc_u, -tc_v, zb + 1.65, 0.25, 1.2, verts=8)                           # entablature
    cyl(LEAD, tc_u, -tc_v, zb + 1.9, 0.5, 1.12, verts=8, r_top=0.95)
    cyl(LEAD, tc_u, -tc_v, zb + 2.4, 0.6, 0.95, verts=8, r_top=0.12)                 # dome
    cyl("#b9a24e", tc_u, -tc_v, zb + 3.0, 0.22, 0.13, verts=8, r_top=0.1)            # ball
    beam(DARK, (tc_u, -tc_v, zb + 3.2), (tc_u, -tc_v, zb + 4.4), 0.03, verts=4)
    beam(DARK, (tc_u - 0.35, -tc_v, zb + 3.8), (tc_u + 0.35, -tc_v, zb + 3.8), 0.03, 0.05)
    beam(DARK, (tc_u, -tc_v - 0.3, zb + 3.8), (tc_u, -tc_v + 0.3, zb + 3.8), 0.03, 0.05)
    beam("#b9a24e", (tc_u - 0.1, -tc_v, zb + 4.1), (tc_u + 0.55, -tc_v, zb + 4.1), 0.02, 0.25)   # vane

    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("st_nicholas_rochester", cam=CAM, lens=45, zoom=0.92)


MAPPED = [-1861.8, 61.4, -1845.9, 47.9, -1838.9, 56.3, -1831.4, 65.5, -1834.1, 67.7, -1831.2, 70.8,
          -1829.7, 72.6, -1840.3, 81.8, -1844.7, 76.9, -1847.0, 79.0]

if __name__ == "__main__":
    out = []
    try:
        if os.environ.get("SN_NOBUILD") != "1":
            out.append(build())
        out.append("foot: [" + ", ".join("%.1f" % c for c in MAPPED) + "]")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
