# St Michael the Archangel RC church (1862-3, Henry Clutton), Hills Terrace, Chatham: Gothic Revival, one wide aisleless nave
# under a single big steep slate roof, the west gable to the street with a large rose window over a small
# gabled porch, stepped buttresses (pinnacled at the west corners and flanking the rose), tall lancets between
# side buttresses, dark brick bands, coped gables with crosses, a stone bellcote on the nave east gable, ridge
# cresting and two small ridge ventilators; a lower slate-roofed chancel off-centre at the east end with a
# stepped triple lancet.
# Walls: yellow stock brick (ch_stock_dk) with dark brick bands and stone dressings, as the Taking Stock survey
# and the old box builder (from photographs) have it; the Gemini image's stone rubble is wrong.
# Built on the mapped OpenStreetMap outline (tile t_-1_1) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_st_michael_chatham.py
# (log: tools/blender/st_michael_chatham.log)
# Modelled in the old box builder's kit frame (u = east along the nave, v = south across it), then turned
# onto the outline's bearing: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, gable_roof, gable_end, cyl, finish, reset

LOG = os.path.join(kit.HERE, "st_michael_chatham.log")

# old builder's kit origin. Y0 from the LIDAR ground round the walls (Terrain.height): 21.7 at the low middle
# of the north side, 22.3 nave NE, 22.8-23.0 along the west front and south side, 23.5 at the chancel SE. The
# old 21.4 left the west door 1.6 m and the vestry door 1.7 m under the ground; walls now go DEEP below Y0.
OX, OZ, Y0 = -605.2, 1162.2, 22.7
DEEP = -1.6
WEST_G, VESTRY_G = 0.27, 0.45                      # ground above Y0 at the west door and the vestry door
AX = Vector((0.997, 0.075)).normalized()           # u in game (x, z)
AY = Vector((-AX.y, AX.x))                         # v in game (x, z)
TURN = math.atan2(-AX.y, AX.x)
CAM = tuple(float(c) for c in os.environ.get("SMC_CAM", "-0.85,-1.0,0.42").split(","))

WALL, ASH, SLATE = "ch_stock_dk", "ch_ashlar_lt", "ch_slate"
# preview colours for game TEX keys that kit.py's preview table lacks (runtime only, kit.py untouched)
kit.GAME_TEX.setdefault("ch_stock_dk", ("yellow_brick", 0.6, "#9c8656"))
kit.GAME_TEX.setdefault("ch_brick_brown", ("Bricks097", 0.6, "#5e4034"))
BAND = "ch_brick_brown"                            # dark brick bands in the stock brick
GLASS, DOOR, DARK, LEAD, IRON = "glass", "#4a3426", "#26231f", "#6e7275", "#44474c"

U0, U1, V0, V1 = -19.35, 8.45, -9.4, 9.4           # nave (mapped)
EAVE, RISE = 7.6, 7.4                              # nave eaves and roof rise (ridge 15.0; mapped _hr 14.8)
CU1, CV0, CV1 = 19.35, -2.7, 6.6                   # chancel east wall, north and south walls (mapped)
CE, CR = 6.0, 4.6                                  # chancel eaves and rise (ridge 10.6)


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
    """Local wall (side, w) -> (Blender face, plane coord, along-mapper). N/S walls at v = w, E/W at u = w."""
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


def lancet(side, w0, c, z0, w, h, glaze=GLASS, sill=True, hood=True, lights=1):
    """Pointed lancet: stone surround, glass just proud, optional mullion, sill and hood-mould."""
    fc, f, m = face_of(side, w0)

    def mp(pts):
        return [(m(t), z) for t, z in pts]
    sur, _, _ = pointed(c, z0 - 0.12, w + 0.36, h + 0.3)
    slab(ASH, fc, f, mp(sur), 0.0, 0.06)
    pts, zs, apex = pointed(c, z0, w, h)
    slab(glaze, fc, f, mp(pts), 0.06, 0.08)
    for i in range(1, lights):
        x = c - w / 2 + w * i / lights
        slab(ASH, fc, f, mp([(x - 0.06, z0), (x + 0.06, z0), (x + 0.06, apex - 0.1), (x - 0.06, apex - 0.1)]), 0.06, 0.12)
    if sill:
        slab(ASH, fc, f, mp([(c - w / 2 - 0.25, z0 - 0.26), (c + w / 2 + 0.25, z0 - 0.26),
                             (c + w / 2 + 0.25, z0 - 0.1), (c - w / 2 - 0.25, z0 - 0.1)]), 0.0, 0.15)
    if hood:
        # hood-mould: a thin pointed band just over the surround
        outer, _, _ = pointed(c, zs - 0.05, w + 0.62, apex - zs + 0.35, 3)
        inner, _, _ = pointed(c, zs - 0.05, w + 0.4, apex - zs + 0.2, 3)
        o = outer[2:]
        i_ = list(reversed(inner[2:]))
        slab(ASH, fc, f, mp(o + i_), 0.04, 0.12)


def door(side, w0, c, w, h, out=0.0, z0=0.0):
    fc, f, m = face_of(side, w0)
    sur, _, _ = pointed(c, z0, w + 0.6, h + 0.45)
    slab(ASH, fc, f, [(m(t), z) for t, z in sur], out, out + 0.08)
    pts, _, _ = pointed(c, z0, w, h)
    slab(DOOR, fc, f, [(m(t), z) for t, z in pts], out + 0.08, out + 0.11)


def hall(u0, u1, v0, v1, eave, rise, west_gable=True, over=0.4, xover=0.2):
    """Church range: walls from below ground to the eaves, gable walls at the ends, slate roof along u."""
    B(WALL, u0, u1, v0, v1, DEEP, eave)
    for x in ((u0 + 0.16, u1 - 0.16) if west_gable else (u1 - 0.16,)):
        gable_end(WALL, x, -v1, -v0, eave, rise - 0.12, t=0.32)
    gable_roof(SLATE, u0, u1, -v1, -v0, eave, rise, over=over, xover=xover)
    B(ASH, u0 - 0.06, u1 + 0.06, v0 - 0.08, v1 + 0.08, eave - 0.3, eave - 0.05)     # eaves course
    B(ASH, u0 - 0.08, u1 + 0.08, v0 - 0.1, v1 + 0.1, DEEP, 0.9)                     # plinth course
    B(IRON, u0 - over * 0.5, u1 + over * 0.5, v0 - over - 0.1, v0 - over + 0.06, eave - 0.45, eave - 0.3)  # gutters
    B(IRON, u0 - over * 0.5, u1 + over * 0.5, v1 + over - 0.06, v1 + over + 0.1, eave - 0.45, eave - 0.3)


def coping(u, v0, v1, eave, rise, cross=True, side=-1.0):
    """Stone coping up both slopes of a gable at u, with a cross on the apex."""
    vm = (v0 + v1) / 2
    k = rise / (vm - v0)
    for va in (v0 - 0.15, v1 + 0.15):
        za = eave - 0.15 * k + 0.12
        beam(ASH, (u, -va, za), (u, -vm, eave + rise + 0.12), 0.55, 0.28)
    # kneelers at the feet of the coping
    for va in (v0 + 0.15, v1 - 0.15):
        B(ASH, u - 0.3, u + 0.3, va - 0.35, va + 0.35, eave - 0.3, eave + 0.25)
    if cross:
        zt = eave + rise + 0.2
        B(ASH, u - 0.22, u + 0.22, vm - 0.22, vm + 0.22, zt, zt + 0.4)
        B(ASH, u - 0.08, u + 0.08, vm - 0.08, vm + 0.08, zt + 0.4, zt + 1.6)
        B(ASH, u - 0.08, u + 0.08, vm - 0.4, vm + 0.4, zt + 1.05, zt + 1.22)


def buttress(u, v, du, dv, h, wm=WALL, w=0.85, d=1.0, stages=2, pinnacle=0.0):
    """Stepped buttress on a wall face at (u, v), outward (du, dv); sloping stone-capped set-offs."""
    o = Vector((du, dv))
    l = Vector((-dv, du))
    p = Vector((u, v))
    for i in range(stages):
        dep = d * (1.0 - 0.45 * i / max(stages - 1, 1))
        z0 = DEEP if i == 0 else h * i / stages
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
    if pinnacle > 0:
        # square stone pinnacle: shaft rising from the top set-off, gabled cap and a pyramid spirelet
        dep = d * 0.55 if stages > 1 else d
        q = p + o * (dep * 0.5)
        zt = h + min(dep * 0.9, 0.7) * 0.5
        s = min(w, dep) * 0.95
        B(ASH, q.x - s / 2, q.x + s / 2, q.y - s / 2, q.y + s / 2, h - 0.2, zt + pinnacle)
        B(ASH, q.x - s / 2 - 0.08, q.x + s / 2 + 0.08, q.y - s / 2 - 0.08, q.y + s / 2 + 0.08, zt + pinnacle, zt + pinnacle + 0.15)
        cyl(ASH, q.x, -q.y, zt + pinnacle + 0.15, 1.3, s * 0.72, verts=4, r_top=0.04)


def rose(u, zc, r):
    """Rose window on the west gable: moulded stone ring, glass, hub, six radiating bars and six foils."""
    beam(ASH, (u + 0.02, 0, zc), (u - 0.16, 0, zc), r + 0.35, verts=24)
    beam(DARK, (u - 0.16, 0, zc), (u - 0.17, 0, zc), r + 0.02, verts=24)
    beam(GLASS, (u - 0.17, 0, zc), (u - 0.19, 0, zc), r, verts=24)
    beam(ASH, (u - 0.19, 0, zc), (u - 0.27, 0, zc), 0.42, verts=12)
    for i in range(6):
        a = math.pi * 2 * i / 6 + math.pi / 2
        p0 = (u - 0.23, -math.cos(a) * 0.4, zc + math.sin(a) * 0.4)
        p1 = (u - 0.23, -math.cos(a) * (r - 0.02), zc + math.sin(a) * (r - 0.02))
        beam(ASH, p0, p1, 0.11, 0.12)
        # a foil (ring) between each pair of bars
        b = a + math.pi / 6
        cx, cz = -math.cos(b) * r * 0.6, zc + math.sin(b) * r * 0.6
        rr = r * 0.3
        n = 8
        for j in range(n):
            t0, t1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
            beam(ASH, (u - 0.23, cx + math.cos(t0) * rr, cz + math.sin(t0) * rr),
                 (u - 0.23, cx + math.cos(t1) * rr, cz + math.sin(t1) * rr), 0.07, 0.1)
    # outer ring of the tracery against the glass
    n = 24
    for j in range(n):
        t0, t1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
        beam(ASH, (u - 0.23, math.cos(t0) * r, zc + math.sin(t0) * r),
             (u - 0.23, math.cos(t1) * r, zc + math.sin(t1) * r), 0.1, 0.12)


def build():
    reset()
    kit.mat(GLASS, "#2a323a")                                     # preview colour only; the game swaps in its glass

    # ---------------- nave and chancel
    hall(U0, U1, V0, V1, EAVE, RISE)
    hall(U1, CU1, CV0, CV1, CE, CR, west_gable=False, over=0.3, xover=0.15)
    coping(U0 + 0.05, V0, V1, EAVE, RISE)
    coping(U1 - 0.05, V0, V1, EAVE, RISE, cross=False)
    coping(CU1 - 0.05, CV0, CV1, CE, CR)
    # dark brick bands round the nave and chancel (sill course and a band at the lancet springing)
    for z0, z1 in ((2.1, 2.3), (5.0, 5.15)):
        B(BAND, U0 - 0.05, U1 + 0.05, V0 - 0.05, V1 + 0.05, z0, z1)
        if z1 < CE:
            B(BAND, U1, CU1 + 0.05, CV0 - 0.05, CV1 + 0.05, z0, z1)

    # ---------------- ridge cresting and two small ridge ventilators
    zr = EAVE + RISE
    n = int((U1 - U0 - 0.6) / 0.6)
    B(IRON, U0 + 0.3, U1 - 0.3, -0.07, 0.07, zr - 0.05, zr + 0.18)
    for i in range(n + 1):
        u = U0 + 0.3 + i * (U1 - U0 - 0.6) / n
        cyl(IRON, u, 0.0, zr + 0.18, 0.4, 0.09, verts=3, r_top=0.02)
    for u in (-11.0, -1.0):
        B(LEAD, u - 0.45, u + 0.45, -0.45, 0.45, zr - 0.4, zr + 0.55)
        B(DARK, u - 0.47, u + 0.47, -0.3, 0.3, zr + 0.05, zr + 0.45)       # louvres
        cyl(LEAD, u, 0.0, zr + 0.55, 0.9, 0.7, verts=4, r_top=0.03)
        B(IRON, u - 0.03, u + 0.03, -0.03, 0.03, zr + 1.45, zr + 1.9)

    # ---------------- bellcote on the nave east gable
    bu0, bu1 = U1 - 0.55, U1 + 0.25
    zb = zr - 1.6
    B(ASH, bu0, bu1, -0.85, 0.85, zb, zr + 1.9)
    B(ASH, bu0 - 0.08, bu1 + 0.08, -0.95, 0.95, zr + 1.9, zr + 2.05)
    for side, w0 in (("W", bu0), ("E", bu1)):
        lancet(side, w0, 0.0, zr + 0.1, 0.8, 1.55, glaze=DARK, sill=False, hood=False)
    gable_end(ASH, (bu0 + bu1) / 2, -0.95, 0.95, zr + 2.05, 0.95, t=bu1 - bu0 + 0.16)
    zt = zr + 3.0
    B(ASH, U1 - 0.2, U1 - 0.04, -0.08, 0.08, zt, zt + 1.1)
    B(ASH, U1 - 0.2, U1 - 0.04, -0.35, 0.35, zt + 0.65, zt + 0.81)

    # ---------------- west front: rose window, porch, lancets, buttresses
    rose(U0, 10.4, 2.15)
    B(ASH, U0 - 0.12, U0, -2.9, 2.9, 7.85, 8.05)                                  # sill band under the rose
    # small gabled porch over the west door
    PU, PV = U0 - 1.3, 1.75
    B(WALL, PU, U0, -PV, PV, DEEP, 3.4)
    B(ASH, PU - 0.08, U0, -PV - 0.08, PV + 0.08, DEEP, 0.5)
    B(ASH, PU - 0.08, U0, -PV - 0.08, PV + 0.08, 3.2, 3.45)
    gable_end(WALL, (PU + U0) / 2 - 0.02, -PV, PV, 3.45, 1.5, t=U0 - PU)
    gable_roof(SLATE, PU, U0, -PV, PV, 3.45, 1.5, over=0.15, xover=0.05)
    for va in (-PV - 0.08, PV + 0.08):
        beam(ASH, (PU - 0.06, -va, 3.5), (PU - 0.06, 0.0, 3.45 + 1.6), 0.4, 0.22)
    B(ASH, PU - 0.15, PU, -0.07, 0.07, 5.0, 5.9)
    B(ASH, PU - 0.15, PU, -0.3, 0.3, 5.5, 5.64)
    door("W", PU, 0.0, 1.5, 2.6, z0=WEST_G)
    for v in (-1.0, 1.0):                                                          # shafts beside the door
        B(ASH, PU - 0.22, PU - 0.02, v * 1.18 - 0.1, v * 1.18 + 0.1, WEST_G - 0.3, WEST_G + 2.3)
    # lancets either side of the porch
    for v in (-5.6, 5.6):
        lancet("W", U0, v, 2.6, 1.0, 3.8)
    # buttresses: two flanking the rose (pinnacled above the eaves) and clasping pairs at the west corners
    for v in (-3.5, 3.5):
        buttress(U0, v, -1.0, 0.0, 8.6, w=0.85, d=0.9, stages=3, pinnacle=1.6)
    for s in (-1.0, 1.0):
        buttress(U0, s * 8.85, -1.0, 0.0, 6.4, w=1.0, d=1.0, stages=2, pinnacle=1.2)
        buttress(U0 + 0.55, s * V1, 0.0, s, 6.4, w=1.0, d=1.0, stages=2)

    # ---------------- nave sides: buttresses and lancets in five bays
    for s, VS in ((-1.0, V0), (1.0, V1)):
        side = "N" if s < 0 else "S"
        for i in range(6):
            u = -17.4 + i * 4.8
            if i > 0:
                buttress(u, VS, 0.0, s, 5.6, w=0.8, d=1.0, stages=2)
            if i < 5:
                lancet(side, VS, u + 2.4, 2.45, 1.0, 4.0)
        buttress(U1 - 0.45, VS, 0.0, s, 5.6, w=0.8, d=1.0, stages=2)
    # nave east wall either side of the chancel
    lancet("E", U1, -6.0, 2.45, 1.0, 4.0)
    lancet("E", U1, 8.0, 2.45, 0.8, 3.4)

    # ---------------- chancel: stepped triple east lancet, side lancets, buttresses
    vm = (CV0 + CV1) / 2
    lancet("E", CU1, vm, 2.4, 1.0, 4.2)
    lancet("E", CU1, vm - 1.55, 2.4, 0.8, 3.3)
    lancet("E", CU1, vm + 1.55, 2.4, 0.8, 3.3)
    beam(ASH, (CU1 + 0.04, -vm, 8.1), (CU1 + 0.14, -vm, 8.1), 0.45, verts=12)       # roundel in the gable
    beam(GLASS, (CU1 + 0.14, -vm, 8.1), (CU1 + 0.16, -vm, 8.1), 0.3, verts=12)
    for u in (11.3, 14.6, 17.6):
        lancet("N", CV0, u, 2.45, 0.8, 2.8)
        lancet("S", CV1, u, 2.45, 0.8, 2.8)
    for s, VS in ((-1.0, CV0), (1.0, CV1)):
        buttress(13.0, VS, 0.0, s, 4.4, w=0.7, d=0.8, stages=2)
        buttress(CU1 - 0.45, VS, 0.0, s, 4.4, w=0.7, d=0.8, stages=2)
    for v in (CV0 + 0.45, CV1 - 0.45):
        buttress(CU1, v, 1.0, 0.0, 4.4, w=0.7, d=0.8, stages=2)
    # vestry door on the chancel south side
    door("S", CV1, 16.1, 0.9, 2.0, z0=VESTRY_G)

    # turn the whole model onto the mapped outline's bearing (vertex data, objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("st_michael_chatham", cam=CAM, lens=45, zoom=0.95)


def game(u, v):
    p = Vector((OX, OZ)) + AX * u + AY * v
    return "%.1f, %.1f" % (p.x, p.y)


MAPPED = [-623.8, 1151.4, -625.2, 1170.1, -597.2, 1172.2, -597.0, 1169.4, -586.5, 1170.2, -585.7, 1161.0,
          -596.7, 1160.1, -596.2, 1153.5]

if __name__ == "__main__":
    out = []
    try:
        if os.environ.get("SMC_NOBUILD") != "1":
            out.append(build())
        pts = ["%.1f, %.1f" % (MAPPED[i], MAPPED[i + 1]) for i in range(0, len(MAPPED), 2)]
        notch = [game(U0, 1.75), game(U0 - 1.3, 1.75), game(U0 - 1.3, -1.75), game(U0, -1.75)]   # west porch
        # the mapped west edge runs from the first point (north) to the second (south): porch goes between
        notch.reverse()
        foot = pts[:1] + notch + pts[1:]
        out.append("foot: [" + ", ".join(foot) + "]")
        out.append("check first point uv: %s" % str(((Vector(MAPPED[:2]) - Vector((OX, OZ))).dot(AX), (Vector(MAPPED[:2]) - Vector((OX, OZ))).dot(AY))))
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
