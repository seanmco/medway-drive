# St Mary Magdalene, Gillingham Green: battlemented west tower of squared grey ragstone with angle
# buttresses, string course, clock on the west face, belfry openings and an octagonal stair turret at the
# south-east corner under a small lead spirelet; flint-and-rubble aisles running west to embrace the tower,
# both battlemented under flat lead roofs, and a battlemented clerestory over the nave; a gabled south porch;
# chancel with a north and a south chapel at the east end under three red-tiled gables with coped east
# gables; a low battlemented vestry on the north side.
# Built on the mapped OpenStreetMap outline (tile t_2_-1) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_st_mary_gillingham.py
# (log: tools/blender/st_mary_gillingham.log)
# Modelled in the old box builder's kit frame (u = east along the nave, v = south across it), then turned
# onto the outline's bearing: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, gable_roof, gable_end, cyl, finish, reset

LOG = os.path.join(kit.HERE, "st_mary_gillingham.log")

OX, OZ, Y0 = 2245.15, -39.14, 32.0
AX = Vector((0.9792, 0.2030)).normalized()        # u in game (x, z)
AY = Vector((-AX.y, AX.x))                        # v in game (x, z)
TURN = math.atan2(-AX.y, AX.x)
CAM = tuple(float(c) for c in os.environ.get("SM_CAM", "-0.75,-1.0,0.42").split(","))

FLINT, TOWER, ASH, TILE = "ch_rag", "ch_ashlar_base", "ch_ashlar_lt", "ch_tile"
# preview colour for the tower stone (the game's TEX entry; kit.py's preview table lacks it)
kit.GAME_TEX.setdefault("ch_ashlar_base", ("large_sandstone_blocks_01", 0.4, "#a39a84"))
GLASS, DOOR, DARK, LEAD = "glass", "#4a3322", "#26231f", "#6e7275"

TU0, TU1, TV0, TV1 = -17.7, -9.7, -3.75, 5.75     # tower plan (mapped west projection)
TH = 20.0                                          # tower body (parapet to 20.6, merlons to 21.4)
AU0, AU1, NV, SV = -13.7, 3.8, -8.3, 9.8          # aisles: west end, east end, north and south walls
NV0, NV1 = -3.45, 4.95                             # nave (clerestory) walls
AE, CE = 5.4, 8.4                                  # aisle and clerestory wall tops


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


def win(side, w0, c, z0, w, h, lights=2, glaze=GLASS, sill=True, segs=3):
    """Pointed traceried window: dressed stone surround, glass just proud, stone mullions."""
    fc, f, m = face_of(side, w0)
    def mp(pts):
        return [(m(t), z) for t, z in pts]
    sur, _, _ = pointed(c, z0 - 0.15, w + 0.44, h + 0.38, segs)
    slab(ASH, fc, f, mp(sur), 0.0, 0.07)
    pts, zs, apex = pointed(c, z0, w, h, segs)
    slab(glaze, fc, f, mp(pts), 0.07, 0.09)
    for i in range(1, lights):
        x = c - w / 2 + w * i / lights
        top = apex - 0.1 if abs(x - c) < 0.01 else zs + (apex - zs) * 0.55
        slab(ASH, fc, f, mp([(x - 0.06, z0), (x + 0.06, z0), (x + 0.06, top), (x - 0.06, top)]), 0.07, 0.13)
    if lights > 2:
        slab(ASH, fc, f, mp([(c - w / 2, zs - 0.05), (c + w / 2, zs - 0.05), (c + w / 2, zs + 0.05), (c - w / 2, zs + 0.05)]), 0.07, 0.12)
    if sill:
        slab(ASH, fc, f, mp([(c - w / 2 - 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.25), (c + w / 2 + 0.25, z0 - 0.1), (c - w / 2 - 0.25, z0 - 0.1)]), 0.0, 0.16)


def door(side, w0, c, w, h, out=0.0):
    fc, f, m = face_of(side, w0)
    sur, _, _ = pointed(c, -0.3, w + 0.6, h + 0.6)
    slab(ASH, fc, f, [(m(t), z) for t, z in sur], out, out + 0.08)
    pts, _, _ = pointed(c, -0.3, w, h + 0.3)
    slab(DOOR, fc, f, [(m(t), z) for t, z in pts], out + 0.08, out + 0.11)


def hall(u0, u1, v0, v1, eave, rise, wm=FLINT, xover=0.15, west_gable=True):
    """Church range: walls from below ground to the eaves, gable walls at both ends, tiled roof along u."""
    B(wm, u0, u1, v0, v1, -1.2, eave)
    for x in ((u0 + 0.16, u1 - 0.16) if west_gable else (u1 - 0.16,)):
        gable_end(wm, x, -v1, -v0, eave, rise - 0.12, t=0.32)
    gable_roof(TILE, u0, u1, -v1, -v0, eave, rise, over=0.35, xover=xover)
    B(ASH, u0, u1 + 0.05, v0 - 0.08, v1 + 0.08, eave - 0.25, eave - 0.05)          # eaves course
    B(ASH, u0, u1 + 0.07, v0 - 0.1, v1 + 0.1, -1.2, 0.45)                           # plinth course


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


def merlons(u0, v0, u1, v1, z, n, key=TOWER, ends=True, w=0.8, d=0.45, h=0.8, cap=True):
    for i in range(n):
        if not ends and i in (0, n - 1):
            continue
        t = i / (n - 1)
        u, v = u0 + (u1 - u0) * t, v0 + (v1 - v0) * t
        if u0 == u1:
            B(key, u - d / 2, u + d / 2, v - w / 2, v + w / 2, z, z + h)
        else:
            B(key, u - w / 2, u + w / 2, v - d / 2, v + d / 2, z, z + h)
        if cap:
            B(ASH, u - (w / 2 + 0.04 if u0 != u1 else d / 2 + 0.04), u + (w / 2 + 0.04 if u0 != u1 else d / 2 + 0.04),
              v - (d / 2 + 0.04 if u0 != u1 else w / 2 + 0.04), v + (d / 2 + 0.04 if u0 != u1 else w / 2 + 0.04), z + h, z + h + 0.1)


def parapet_run(u0, v0, u1, v1, z, n, key=FLINT, t=0.35, ph=0.5, mh=0.5):
    """A battlemented parapet along one straight wall top (axis-aligned), with a stone coping course."""
    if v0 == v1:
        B(key, u0, u1, v0 - t / 2, v0 + t / 2, z, z + ph)
        B(ASH, u0, u1, v0 - t / 2 - 0.05, v0 + t / 2 + 0.05, z + ph - 0.1, z + ph)
    else:
        B(key, u0 - t / 2, u0 + t / 2, v0, v1, z, z + ph)
        B(ASH, u0 - t / 2 - 0.05, u0 + t / 2 + 0.05, v0, v1, z + ph - 0.1, z + ph)
    merlons(u0 + (0.4 if v0 == v1 else 0.0), v0 + (0.0 if v0 == v1 else 0.4), u1 - (0.4 if v0 == v1 else 0.0),
            v1 - (0.0 if v0 == v1 else 0.4), z + ph, n, key=key, w=0.7, d=t, h=mh, cap=False)


def build():
    reset()
    kit.mat(GLASS, "#2a323a")                                 # preview colour only; the game swaps in its glass

    # ---------------- aisles (running west to embrace the tower) and the nave clerestory
    B(FLINT, AU0, AU1, NV, SV, -1.2, AE)
    B(ASH, AU0 - 0.07, AU1, NV - 0.1, SV + 0.1, -1.2, 0.45)                       # plinth course
    B(ASH, AU0 - 0.05, AU1, NV - 0.06, SV + 0.06, AE - 0.3, AE - 0.1)              # string under the parapet
    B(LEAD, AU0 + 0.2, AU1, NV + 0.2, SV - 0.2, AE, AE + 0.06)                     # flat lead aisle roofs
    parapet_run(AU0, NV, AU1, NV, AE, 13)                                          # north aisle
    parapet_run(AU0, SV, AU1, SV, AE, 13)                                          # south aisle
    parapet_run(AU0, NV, AU0, TV0, AE, 4)                                          # west ends beside the tower
    parapet_run(AU0, TV1, AU0, SV, AE, 4)
    B(FLINT, TU1, AU1, NV0, NV1, AE, CE)                                           # clerestory
    B(ASH, TU1, AU1, NV0 - 0.06, NV1 + 0.06, CE - 0.3, CE - 0.1)
    gable_roof(LEAD, TU1, AU1, -NV1 + 0.2, -NV0 - 0.2, CE, 0.9, over=0.0, xover=0.0)
    parapet_run(TU1, NV0, AU1, NV0, CE, 10)
    parapet_run(TU1, NV1, AU1, NV1, CE, 10)
    gable_end(FLINT, AU1 - 0.16, -NV1, -NV0, CE, 1.0, t=0.32)                      # nave east gable (chancel arch)

    # ---------------- chancel, north and south chapels: three tiled ranges with coped east gables
    hall(AU1, 17.75, -3.45, 5.45, 6.0, 4.2)                                        # chancel (ridge 10.2)
    hall(AU1, 17.75, -8.25, -3.45, 5.2, 3.0, xover=0.05)                           # north chapel
    hall(AU1, 14.35, 5.45, 9.8, 5.0, 2.7, xover=0.05)                              # south chapel
    coping(17.67, -3.45, 5.45, 6.0, 4.2)
    coping(17.67, -8.25, -3.45, 5.2, 3.0, finial=False)
    coping(14.27, 5.45, 9.8, 5.0, 2.7, finial=False)
    # battlemented vestry along the north chapel
    B(FLINT, AU1, 15.4, -9.8, -8.25, -1.2, 3.4)
    B(LEAD, AU1, 15.2, -9.6, -8.25, 3.4, 3.45)
    parapet_run(AU1 + 0.2, -9.8, 15.4, -9.8, 3.4, 9)
    parapet_run(15.4, -9.8, 15.4, -8.25, 3.4, 2)
    B(ASH, AU1, 15.47, -9.9, -8.25, -1.2, 0.45)

    # ---------------- windows
    for u in (-11.7, -6.2, -1.2):
        win("N", NV, u, 1.6, 1.5, 2.6)
    for u in (-11.7, -7.4, 1.6):
        win("S", SV, u, 1.6, 1.5, 2.6)
    for u in (6.8, 11.6):
        win("S", SV, u, 1.5, 1.5, 2.4)
    door("S", SV, 9.2, 0.9, 2.0)                                                   # priest's door
    for u in (-7.9, -4.4, -0.9, 2.6):                                              # clerestory
        win("N", NV0, u, 6.55, 1.2, 1.3, lights=2, sill=False, segs=2)
        win("S", NV1, u, 6.55, 1.2, 1.3, lights=2, sill=False, segs=2)
    win("W", AU0, -6.05, 1.8, 1.4, 2.4)                                            # aisle west windows
    win("W", AU0, 7.8, 1.8, 1.4, 2.4)
    win("E", 17.75, 1.0, 1.9, 3.2, 4.7, lights=3)                                  # chancel east window
    win("E", 17.75, -5.85, 1.6, 1.9, 2.9, lights=2)                                # north chapel east
    win("E", 14.35, 7.6, 1.5, 1.7, 2.6, lights=2)                                  # south chapel east
    win("S", 5.45, 16.05, 2.2, 1.4, 2.6, lights=2)                                 # chancel south, east of the chapel
    win("N", -8.25, 16.6, 1.8, 0.9, 2.2, lights=1)
    win("N", -9.8, 9.6, 1.0, 1.0, 1.4, lights=1)                                   # vestry

    # ---------------- buttresses
    for u in (-9.0, -3.7, 1.4):
        buttress(u, NV, 0.0, -1.0, 4.6)
    for u in (-9.55, 3.8, 14.0):
        buttress(u, SV, 0.0, 1.0, 4.6)
    for v in (-3.45, 5.3):
        buttress(17.75, v, 1.0, 0.0, 5.2, w=0.75, d=0.9)
    buttress(17.75, -7.85, 1.0, 0.0, 4.6, w=0.7, d=0.8)
    buttress(14.35, 9.4, 1.0, 0.0, 4.4, w=0.7, d=0.8)

    # ---------------- south porch
    PU0, PU1, PV = -5.0, -1.4, 12.6
    B(FLINT, PU0, PU1, SV, PV, -1.2, 3.0)
    gable_end(FLINT, -PV + 0.16, PU0, PU1, 3.0, 1.9, t=0.32, axis="y")
    gable_roof(TILE, PU0, PU1, -PV, -SV, 3.0, 2.0, over=0.3, xover=0.05, axis="y")
    coping_v(PV + 0.02, PU0, PU1, 3.0, 2.0)
    door("S", PV, (PU0 + PU1) / 2, 1.4, 2.3)
    B(ASH, PU0 - 0.05, PU1 + 0.05, SV, PV + 0.05, -1.2, 0.4)
    for u in (PU0, PU1):
        buttress(u, PV, 0.0, 1.0, 2.2, w=0.5, d=0.6, stages=1)

    # ---------------- west tower
    B(TOWER, TU0, TU1, TV0, TV1, -1.2, TH)
    B(TOWER, TU0 - 0.25, TU1, TV0 - 0.25, TV1 + 0.25, -1.2, 0.9)                   # plinth
    B(ASH, TU0 - 0.3, TU1, TV0 - 0.3, TV1 + 0.3, 0.9, 1.1)
    for z in (6.4, 12.9):                                                          # string courses
        B(ASH, TU0 - 0.12, TU1 + 0.12, TV0 - 0.12, TV1 + 0.12, z, z + 0.25)
    B(ASH, TU0 - 0.18, TU1 + 0.18, TV0 - 0.18, TV1 + 0.18, TH - 0.3, TH)           # corbel course
    for (a, b, c, d) in ((TU0 - 0.1, TU1 + 0.1, TV0 - 0.1, TV0 + 0.35), (TU0 - 0.1, TU1 + 0.1, TV1 - 0.35, TV1 + 0.1),
                         (TU0 - 0.1, TU0 + 0.35, TV0 + 0.35, TV1 - 0.35), (TU1 - 0.35, TU1 + 0.1, TV0 + 0.35, TV1 - 0.35)):
        B(TOWER, a, b, c, d, TH, TH + 0.6)                                         # parapet
    B(LEAD, TU0 + 0.3, TU1 - 0.3, TV0 + 0.3, TV1 - 0.3, TH, TH + 0.05)
    zc = TH + 0.6
    merlons(TU0 + 0.3, TV0 + 0.12, TU1 - 0.3, TV0 + 0.12, zc, 6)
    merlons(TU0 + 0.3, TV1 - 0.12, TU1 - 0.3, TV1 - 0.12, zc, 6)
    merlons(TU0 + 0.12, TV0 + 0.3, TU0 + 0.12, TV1 - 0.3, zc, 7, ends=False)
    merlons(TU1 - 0.12, TV0 + 0.3, TU1 - 0.12, TV1 - 0.3, zc, 7, ends=False)
    # angle buttresses at the two west corners, three stages up to the upper string course
    for (u, v, du, dv) in ((TU0, -2.9, -1.0, 0.0), (TU0, 4.9, -1.0, 0.0), (-16.85, TV0, 0.0, -1.0), (-16.85, TV1, 0.0, 1.0)):
        buttress(u, v, du, dv, 12.6, wm=TOWER, w=1.1, d=1.3, stages=3)
    # west door, west window and clock
    door("W", TU0, 1.0, 1.6, 2.6)
    B(ASH, TU0 - 0.12, TU0, -0.4, 2.4, 3.3, 3.45)                                  # label over the door
    win("W", TU0, 1.0, 3.9, 1.8, 2.25, lights=2)                                   # clear of the 6.4 string course
    cz = 10.1
    beam("#b9a24e", (TU0 - 0.01, -1.0, cz), (TU0 - 0.09, -1.0, cz), 1.05, verts=16)
    beam("#1c2027", (TU0 - 0.09, -1.0, cz), (TU0 - 0.13, -1.0, cz), 0.92, verts=16)
    beam("#b9a24e", (TU0 - 0.15, -1.0, cz - 0.05), (TU0 - 0.15, -1.0, cz + 0.65), 0.05, 0.04)    # hands
    beam("#b9a24e", (TU0 - 0.15, -1.0 + 0.05, cz), (TU0 - 0.15, -1.0 - 0.45, cz - 0.2), 0.05, 0.04)
    # small lancets in the middle stage and two-light belfry openings on every face
    win("N", TV0, -14.6, 8.4, 0.6, 1.8, lights=1)
    win("S", TV1, -14.6, 8.4, 0.6, 1.8, lights=1)
    for side, w0, c in (("W", TU0, 1.0), ("E", TU1, 1.0), ("N", TV0, -13.7), ("S", TV1, -14.1)):
        win(side, w0, c, 14.6, 1.7, 3.4, lights=2, glaze=DARK)
    # octagonal stair turret at the south-east corner, under a small lead spirelet and vane
    tu, tv, tr = -9.95, 5.55, 1.35
    cyl(TOWER, tu, -tv, -1.2, TH + 2.4 + 1.2, tr, verts=8)
    for z in (6.4, 12.9):
        cyl(ASH, tu, -tv, z, 0.25, tr + 0.12, verts=8)
    cyl(ASH, tu, -tv, TH + 2.1, 0.3, tr + 0.15, verts=8)
    cyl(LEAD, tu, -tv, TH + 2.4, 2.8, tr + 0.05, verts=8, r_top=0.04)
    beam(DARK, (tu, -tv, TH + 5.1), (tu, -tv, TH + 6.4), 0.04, verts=4)
    beam(DARK, (tu - 0.45, -tv, TH + 6.0), (tu + 0.45, -tv, TH + 6.0), 0.04, 0.08)
    for z in (3.0, 9.0, 15.5):                                                     # stair slits
        a = math.radians(-22.5)
        box(DARK, tu + math.cos(a) * (tr * 0.924 + 0.01), -tv + math.sin(a) * (tr * 0.924 + 0.01), z, 0.05, 0.22, 0.9, rot=a)

    # turn the whole model onto the mapped outline's bearing (vertex data, objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("st_mary_gillingham", cam=CAM, lens=45, zoom=0.92)


def game(u, v):
    p = Vector((OX, OZ)) + AX * u + AY * v
    return "%.1f, %.1f" % (p.x, p.y)


MAPPED = [2228.6, -46.4, 2232.4, -45.6, 2233.4, -50.1, 2250.6, -46.5, 2250.9, -48.0, 2262.2, -45.6, 2261.9, -44.1,
          2264.2, -43.6, 2261.4, -30.2, 2258.1, -30.9, 2257.2, -26.6, 2229.7, -32.3, 2230.6, -36.3, 2226.6, -37.1]

if __name__ == "__main__":
    out = []
    try:
        if os.environ.get("SM_NOBUILD") != "1":
            out.append(build())
        pts = ["%.1f, %.1f" % (MAPPED[i], MAPPED[i + 1]) for i in range(0, len(MAPPED), 2)]
        notch = [game(-1.4, 9.83), game(-1.4, 12.6), game(-5.0, 12.6), game(-5.0, 9.83)]   # south porch
        foot = pts[:11] + notch + pts[11:]
        out.append("foot: [" + ", ".join(foot) + "]")
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
