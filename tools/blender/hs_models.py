# Old High Street dip, Star Hill (Rochester) to Chatham: six scenery models for tile -2_0, built from the mapped
# footprints (OpenStreetMap, data/tiles/t_-2_0.json) and LIDAR heights (tools/hs_heights.gd writes
# tools/blender/hs_heights.json), checked by eye against the owner's Street View screenshots (docs/
# OWNER_REQUESTS_2_0.md section 5) and the renders docs/gemini/streets/old_high_street_dip.png,
# high_street_railway_bridge.png and nags_head.png.
#
#   hs_rail_bridge     the riveted pale green plate-girder railway bridge over the High Street: arched bracing on
#                      riveted columns standing at the kerb edge (both lanes clear, 4.75 m = 15'6" headroom at the
#                      kerbs), dark brick abutments with stone-capped piers, "15'6"" warning signs on both approaches
#   hs_retaining_wall  the tall dark-brick retaining wall with black railings along the south-west side of the dip
#   hs_warehouse       the yellow stock-brick warehouse range above the wall, with a faded painted company sign
#   hs_instruments     the corner building opposite the pub: stock brick with red bands and a painted wall sign
#   hs_nags_head       The Nags Head, No. 292 (scenery only): white weatherboard, slate roof, black frames,
#                      dark fascia with the name, hanging sign, baskets, raised pavement with a railing
#   hs_flats           the modern four-storey flats opposite (pale render, yellow brick, glass balconies)
#
# Company names on the painted signs are invented. Run:
#   blender-launcher.exe --background --python tools/blender/hs_models.py   (optional env HS_ONLY=name,name)
# Every model is authored in game coordinates about its own origin: Blender x = game x - OX,
# y = -(game z - OZ), z = game height (absolute); the game places it at (OX, 0, OZ) without rotation.
import bpy, bmesh, math, os, sys, json, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import reset, finish, mat, beam, cyl, prism

kit.GAME_TEX.update({
    "hs_brick_dark": ("brick_bridge_gemini", 0.45, "#4e3b33"),
    "hs_stock": ("stock_brick_gemini", 0.8, "#bfa676"),
    "hs_board": ("weatherboard_gemini", 0.6, "#e9e8e2"),
    "hs_slate": ("slate_gemini", 0.45, "#4f545c"),
    "hs_render": ("Plaster001", 0.5, "#ebe7dc"),
})

LOG = os.path.join(kit.HERE, "hs_models.log")
HJ = json.load(open(os.path.join(kit.HERE, "hs_heights.json")))

STEEL, STEEL_DK = "#a3b89c", "#7d9378"   # pale green paint, and the same in the shade under the deck (flat colours)
BRICK_DK, STOCK, RED = "hs_brick_dark", "hs_stock", "ch_brick_red"
STONE, SLATE, BOARD, RENDER = "ch_greystone", "hs_slate", "hs_board", "hs_render"
IRON = "#141517"
GLASS = "#1b2228"

ORIGIN = [0.0, 0.0]


# ------------------------------------------------------------------------------------------------ helpers

def ground(x, z):
    for g in HJ.values():
        if not isinstance(g, dict) or "x0" not in g:
            continue
        fx, fz = x - g["x0"], z - g["z0"]
        if 0 <= fx <= g["nx"] - 1 and 0 <= fz <= g["nz"] - 1:
            i, j = min(int(fx), g["nx"] - 2), min(int(fz), g["nz"] - 2)
            tx, tz = fx - i, fz - j
            h = g["h"]
            a = h[j * g["nx"] + i] * (1 - tx) + h[j * g["nx"] + i + 1] * tx
            b = h[(j + 1) * g["nx"] + i] * (1 - tx) + h[(j + 1) * g["nx"] + i + 1] * tx
            return a * (1 - tz) + b * tz
    raise ValueError("no ground at %.1f, %.1f" % (x, z))


def B(x, z):
    """Game point -> Blender plan point."""
    return Vector((x - ORIGIN[0], -(z - ORIGIN[1])))


def BV(dx, dz):
    """Game direction -> Blender plan direction."""
    return Vector((dx, -dz))


def norm2(v):
    l = math.hypot(v[0], v[1])
    return (v[0] / l, v[1] / l)


def closed(key, verts, faces):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("solid", bm, key)


BOXF = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def solid(key, vs):
    """Eight corners: bottom ring then the matching top ring."""
    return closed(key, vs, BOXF)


class Fr:
    """A wall frame: P origin (Blender plan), A along the wall (left to right as seen from outside),
    F outward normal; u along A, d out along F (0 = wall face), z absolute height."""

    def __init__(self, P, A, F, L=0.0):
        self.P, self.A, self.F, self.L = Vector(P), Vector(A), Vector(F), L

    def at(self, u, d=0.0):
        return self.P + self.A * u + self.F * d

    def p3(self, u, d, z):
        q = self.at(u, d)
        return (q.x, q.y, z)

    def box(self, key, u0, u1, d0, d1, z0, z1, zb0=None, zb1=None):
        if u1 - u0 < 1e-3 or d1 - d0 < 1e-3:
            return None
        zb0 = z0 if zb0 is None else zb0
        zb1 = z1 if zb1 is None else zb1
        if z1 - z0 < 1e-3 and zb1 - zb0 < 1e-3:
            return None
        vs = []
        for top in (False, True):
            for (u, d, e) in ((u0, d0, 0), (u1, d0, 1), (u1, d1, 1), (u0, d1, 0)):
                z = (zb1 if e else z1) if top else (zb0 if e else z0)
                vs.append(self.p3(u, d, z))
        return solid(key, vs)


def fr_from_dir(P, F):
    F = Vector(F).normalized()
    return Fr(P, Vector((-F.y, F.x)), F)


def frame(g0, g1, out_hint):
    """Frame on the wall from game point g0 to g1, facing the side of game point out_hint."""
    p0, p1 = B(*g0), B(*g1)
    dv = p1 - p0
    L = dv.length
    dv /= L
    F = Vector((dv.y, -dv.x))
    if F.dot(B(*out_hint) - (p0 + p1) * 0.5) < 0:
        F = -F
    A = Vector((-F.y, F.x))
    P = p0 if A.dot(dv) > 0 else p1
    return Fr(P, A, F, L)


def text(key, s, fr, u, z, size, d=0.03, width=None):
    """Flat lettering on a wall frame, centred on u, baseline at z, reading left to right from outside."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s
    cu.size = size
    cu.align_x = "CENTER"
    cu.resolution_u = 2
    ob = bpy.data.objects.new("t", cu)
    bpy.context.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    if len(me.vertices) == 0:
        return None
    xs = [v.co.x for v in me.vertices]
    w = max(xs) - min(xs)
    k = 1.0 if (width is None or w <= width) else width / w
    for v in me.vertices:
        x, y = v.co.x, v.co.y
        q = fr.at(u + x * k, d)
        v.co = Vector((q.x, q.y, z + y * k))
    me.update()
    me.materials.append(mat(key))
    o = bpy.data.objects.new("text", me)
    bpy.context.collection.objects.link(o)
    return o


def window(fr, u, z0, w, h, fk=IRON, gk=GLASS, bars=(1, 1), sill=None, lintel=None, t=0.07):
    fr.box(gk, u - w / 2, u + w / 2, 0.0, 0.02, z0, z0 + h)
    fr.box(fk, u - w / 2, u - w / 2 + t, 0.0, 0.06, z0, z0 + h)
    fr.box(fk, u + w / 2 - t, u + w / 2, 0.0, 0.06, z0, z0 + h)
    fr.box(fk, u - w / 2, u + w / 2, 0.0, 0.06, z0, z0 + t)
    fr.box(fk, u - w / 2, u + w / 2, 0.0, 0.06, z0 + h - t, z0 + h)
    nx, nz = bars
    for i in range(1, nx + 1):
        x = u - w / 2 + w * i / (nx + 1)
        fr.box(fk, x - 0.02, x + 0.02, 0.0, 0.045, z0, z0 + h)
    for j in range(1, nz + 1):
        zz = z0 + h * j / (nz + 1)
        fr.box(fk, u - w / 2, u + w / 2, 0.0, 0.045, zz - 0.025, zz + 0.025)
    if sill:
        fr.box(sill, u - w / 2 - 0.1, u + w / 2 + 0.1, 0.0, 0.12, z0 - 0.1, z0)
    if lintel:
        fr.box(lintel, u - w / 2 - 0.15, u + w / 2 + 0.15, 0.0, 0.04, z0 + h, z0 + h + 0.25)


def tri_face(key, fr, pts, d0, d1):
    """A triangular plate in the wall plane: pts are three (u, z) points, from d0 to d1 out."""
    vs = [fr.p3(u, d, z) for d in (d0, d1) for (u, z) in pts]
    return closed(key, vs, [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])


def gable_wall(key, fr, u, ut, d0, d1, ze, zr):
    dm = (d0 + d1) * 0.5
    vs = [fr.p3(uu, dd, zz) for uu in (u, u + ut) for (dd, zz) in ((d0, ze), (d1, ze), (dm, zr))]
    return closed(key, vs, [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])


def gable_roof(key, fr, u0, u1, d0, d1, ze, rise, ov=0.3, xo=0.3):
    """Pitched roof, ridge along u over d0..d1 (d1 the front), eaves at ze."""
    dm = (d0 + d1) * 0.5
    zr = ze + rise
    k = rise / ((d1 - d0) * 0.5)
    z1 = ze - ov * k
    a, b = u0 - xo, u1 + xo
    vs = [fr.p3(a, d1 + ov, z1), fr.p3(b, d1 + ov, z1), fr.p3(b, dm, zr), fr.p3(a, dm, zr),
          fr.p3(a, d0 - ov, z1), fr.p3(b, d0 - ov, z1)]
    return closed(key, vs, [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)])


def hip_roof(key, fr, u0, u1, d0, d1, ze, rise, ov=0.3):
    u0, u1, d0, d1 = u0 - ov, u1 + ov, d0 - ov, d1 + ov
    W, D = u1 - u0, d1 - d0
    h = min(W, D) * 0.5
    zr = ze + rise
    zz = ze - ov * rise / h
    if W >= D:
        r0, r1 = (u0 + h, (d0 + d1) / 2), (u1 - h, (d0 + d1) / 2)
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4), (3, 2, 1, 0)]
    else:
        r0, r1 = ((u0 + u1) / 2, d0 + h), ((u0 + u1) / 2, d1 - h)
        f = [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (3, 2, 1, 0)]
    vs = [fr.p3(u0, d0, zz), fr.p3(u1, d0, zz), fr.p3(u1, d1, zz), fr.p3(u0, d1, zz),
          fr.p3(r0[0], r0[1], zr), fr.p3(r1[0], r1[1], zr)]
    return closed(key, vs, f)


def chimney(fr, u, d, z0, z1, w=0.9, dp=0.6, key=RED, pots=2):
    fr.box(key, u - w / 2, u + w / 2, d - dp / 2, d + dp / 2, z0, z1)
    fr.box(STONE, u - w / 2 - 0.06, u + w / 2 + 0.06, d - dp / 2 - 0.06, d + dp / 2 + 0.06, z1, z1 + 0.12)
    for i in range(pots):
        q = fr.at(u - w / 2 + w * (i + 0.5) / pots, d)
        cyl("#9a4b2e", q.x, q.y, z1 + 0.12, 0.45, 0.12, 6)


def railing(pts, z_of, key=IRON, post=1.8, bar=0.0, h=1.05):
    """Railing along a list of Blender plan points; z_of(i) = foot height at point i."""
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        za, zb = z_of(i), z_of(i + 1)
        beam(key, (a.x, a.y, za + h), (b.x, b.y, zb + h), 0.045, 0.045)
        beam(key, (a.x, a.y, za + 0.15), (b.x, b.y, zb + 0.15), 0.035, 0.035)
        L = (b - a).length
        n = max(1, int(L / post + 0.5))
        for k in range(n):
            t = k / n
            q = a.lerp(b, t)
            z = za + (zb - za) * t
            beam(key, (q.x, q.y, z - 0.05), (q.x, q.y, z + h + 0.03), 0.05, 0.05)
        if bar > 0:
            m = max(1, int(L / bar))
            for k in range(1, m):
                t = k / m
                q = a.lerp(b, t)
                z = za + (zb - za) * t
                beam(key, (q.x, q.y, z + 0.15), (q.x, q.y, z + h), 0.022, 0.022)
    q = pts[-1]
    beam(key, (q.x, q.y, z_of(len(pts) - 1) - 0.05), (q.x, q.y, z_of(len(pts) - 1) + h + 0.03), 0.05, 0.05)


def high_street():
    """The High Street centre line through the dip: [(x, z, old height, new height)]."""
    for r in HJ["high_street"]:
        if r["highway"] != "footway" and any(-1345 < p[0] < -1320 for p in r["pts"]):
            return [tuple(p) for p in r["pts"]]
    raise ValueError("High Street not found")


def along(pts, x):
    """Interpolated (old, new) heights of the polyline at game x."""
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if min(a[0], b[0]) <= x <= max(a[0], b[0]) and a[0] != b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
    return pts[0][2], pts[0][3]


# ------------------------------------------------------------------------------------------- the bridge

BR_O = (-1226.95, 683.1)          # crossing of the corridor centre line and the High Street centre line
BR_R = norm2((0.4392, 0.8984))    # along the railway (south-south-east)
BR_N = (BR_R[1], -BR_R[0])        # across the railway (east-north-east)
BR_HN = norm2((-0.403, 0.915))    # across the High Street (south)
BR_NH = BR_N[0] * BR_HN[0] + BR_N[1] * BR_HN[1]
BR_RH = BR_R[0] * BR_HN[0] + BR_R[1] * BR_HN[1]
BR_LINES = (-4.3, 0.0, 4.3)       # girder lines across the corridor (outer ones just outside the generated decks)
BR_KERB = 3.6                      # column centres: 0.35 m outside the 6.5 m carriageway
BR_ON, BR_OS = -5.35, 10.5         # abutment faces (offsets across the High Street; the south one behind the
                                   # St Margaret's Banks service lane, which runs under the bridge at 6 to 10 m)
BR_S = 11.0                        # springing of the arched bracing: road 6.25 + 4.75 m (15'6")
BR_U = 11.95                       # underside of the main girders (deck underside 12.1)


KO = {}                            # (girder line, side) -> column offset putting it 3.6 m from the real centre line


def hs_dist(x, z):
    best = 1e9
    for r in HJ["high_street"]:
        if r["highway"] == "footway":
            continue
        p = r["pts"]
        for i in range(len(p) - 1):
            ax, az, bx, bz = p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]
            dx, dz = bx - ax, bz - az
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / max(dx * dx + dz * dz, 1e-6)))
            best = min(best, math.hypot(x - ax - dx * t, z - az - dz * t))
    return best


def gp(c, o):
    """Game point on girder line c at offset o across the High Street (south positive)."""
    t = (o - BR_NH * c) / BR_RH
    return (BR_O[0] + BR_N[0] * c + BR_R[0] * t, BR_O[1] + BR_N[1] * c + BR_R[1] * t)


def bp(c, o):
    return B(*gp(c, o))


def para(key, c0, c1, o0, o1, z0, z1):
    vs = [(*bp(c, o), z) for z in (z0, z1) for (c, o) in ((c0, o0), (c1, o0), (c1, o1), (c0, o1))]
    return solid(key, vs)


def rib(pts, key=STEEL, w=0.16, h=0.3):
    for i in range(len(pts) - 1):
        beam(key, pts[i], pts[i + 1], w, h)


def arch_pts(a, b, za, zb, crown, n=12, half=False):
    """Points of an arch rib from plan point a (height za) to b (zb) rising to `crown`; half: a quarter
    curve from a up to the crown at b."""
    out = []
    for i in range(n + 1):
        s = i / n
        q = a.lerp(b, s)
        base = za + (zb - za) * s
        if half:
            z = za + (crown - za) * math.sin(0.5 * math.pi * s)
        else:
            z = base + (crown - max(za, zb)) * math.sin(math.pi * s)
        out.append((q.x, q.y, z))
    return out


def sign_post(P, F, g, lines):
    """UK low-bridge warning: red-bordered triangle with the height, and a plate below, on a grey post."""
    fr = fr_from_dir(P, F)
    cyl("#8c8f92", P.x, P.y, g - 0.4, 3.45, 0.045, 8)
    zb = g + 2.25
    tri_face("#c0262c", fr, [(-0.47, zb), (0.47, zb), (0.0, zb + 0.82)], 0.05, 0.08)
    tri_face("#f2f2ee", fr, [(-0.33, zb + 0.09), (0.33, zb + 0.09), (0.0, zb + 0.66)], 0.08, 0.085)
    text("#111111", lines[0], fr, 0.0, zb + 0.17, 0.15, d=0.09, width=0.42)
    fr.box("#f2f2ee", -0.36, 0.36, 0.05, 0.08, zb - 0.45, zb - 0.1)
    fr.box("#111111", -0.36, 0.36, 0.08, 0.083, zb - 0.45, zb - 0.42)
    text("#111111", lines[1], fr, 0.0, zb - 0.37, 0.17, d=0.09, width=0.6)


def bridge():
    ORIGIN[:] = BR_O
    rB = BV(*BR_R)
    nB = BV(*BR_N)
    o_n, o_s = BR_ON - 0.6, BR_OS + 0.6
    KO.clear()
    for c in BR_LINES:
        for sg in (-1, 1):
            o = sg * BR_KERB
            for _ in range(8):
                o += sg * (BR_KERB - hs_dist(*gp(c, o)))
            KO[(c, sg)] = o
    cols = []
    for c in BR_LINES:
        a, b = bp(c, o_n), bp(c, o_s)
        L = (b - a).length
        if c != 0.0:
            F = nB * (1.0 if c > 0 else -1.0)
            fr = fr_from_dir(a, F)
            if fr.A.dot(b - a) < 0:
                fr.P = b
            fr.L = L
            # plate girder web, flanges, stiffeners, rivet strips, cover plates
            fr.box(STEEL, 0, L, -0.06, 0.06, BR_U, 14.45)
            fr.box(STEEL, 0, L, -0.3, 0.3, 14.45, 14.57)
            fr.box(STEEL_DK, 0, L, -0.3, 0.3, BR_U - 0.12, BR_U)
            fr.box(STEEL, 0, L, 0.06, 0.09, 14.25, 14.3)
            fr.box(STEEL, 0, L, 0.06, 0.09, BR_U + 0.15, BR_U + 0.2)
            n = int(L / 1.3)
            for i in range(n + 1):
                u = 0.15 + (L - 0.3) * i / n
                fr.box(STEEL, u - 0.06, u + 0.06, 0.06, 0.2, BR_U, 14.45)
                if i % 3 == 0:
                    fr.box(STEEL, u - 0.25, u + 0.25, 0.06, 0.08, BR_U + 0.05, 14.4)
            # lattice parapet on top
            fr.box(STEEL, 0, L, -0.05, 0.05, 15.42, 15.52)
            fr.box(STEEL, 0, L, -0.05, 0.05, 14.57, 14.65)
            m = int(L / 1.3)
            for i in range(m + 1):
                u = L * i / m
                fr.box(STEEL, u - 0.04, u + 0.04, -0.04, 0.04, 14.57, 15.45)
                if i < m:
                    u2 = L * (i + 1) / m
                    beam(STEEL, fr.p3(u, 0, 14.65), fr.p3(u2, 0, 15.42), 0.035, 0.035)
                    beam(STEEL, fr.p3(u, 0, 15.42), fr.p3(u2, 0, 14.65), 0.035, 0.035)
            # headroom plate over the road
            t0 = (0.0 - BR_NH * c) / BR_RH - (-0.0)
            mid = bp(c, 0.0)
            um = (mid - fr.P).dot(fr.A)
            fr.box("#111111", um - 0.6, um + 0.6, 0.2, 0.23, 12.35, 12.85)
            text("#f2f2ee", "15'6\"", fr, um, 12.45, 0.32, d=0.235, width=1.05)
        else:
            beam(STEEL_DK, (a.x, a.y, BR_U - 0.15), (b.x, b.y, BR_U - 0.15), 0.45, 0.3)
        # columns at both kerbs
        for sg in (-1, 1):
            o = KO[(c, sg)]
            gx, gz = gp(c, o)
            g = ground(gx, gz)
            q = B(gx, gz)
            cols.append((round(gx, 2), round(gz, 2), round(g, 2)))
            cf = Fr(q, rB, nB)
            cf.box(STONE, -0.38, 0.38, -0.38, 0.38, g - 0.4, g + 0.45)
            cf.box(STEEL, -0.3, 0.3, -0.3, 0.3, g + 0.45, g + 0.8)
            cf.box(STEEL, -0.21, 0.21, -0.21, 0.21, g + 0.8, BR_S - 0.15)
            for su in (-0.2, 0.2):
                for sd in (-0.2, 0.2):
                    cf.box(STEEL, su - 0.035, su + 0.035, sd - 0.035, sd + 0.035, g + 0.8, BR_S - 0.15)
            cf.box(STEEL, -0.34, 0.34, -0.34, 0.34, BR_S - 0.15, BR_S + 0.05)
            cf.box(STEEL, -0.22, 0.22, -0.22, 0.22, BR_S + 0.05, BR_U)
        # arched bracing in the girder line: main span between the kerb columns, side spans to the abutments
        kn, ks = bp(c, KO[(c, -1)]), bp(c, KO[(c, 1)])
        an, as_ = bp(c, BR_ON), bp(c, BR_OS)
        d = (ks - kn).normalized()
        main = arch_pts(kn + d * 0.25, ks - d * 0.25, BR_S + 0.1, BR_S + 0.1, BR_U - 0.1)
        rib(main)
        rib(arch_pts(kn - d * 0.25, an, BR_S + 0.1, BR_U - 0.1, BR_U - 0.1, n=6, half=True))
        rib(arch_pts(ks + d * 0.25, as_, BR_S + 0.1, BR_U - 0.1, BR_U - 0.1, n=10, half=True))
        for s in (0.1, 0.22, 0.36, 0.64, 0.78, 0.9):
            p = main[int(round(s * (len(main) - 1)))]
            if BR_U - 0.15 - p[2] > 0.15:
                beam(STEEL, (p[0], p[1], p[2] + 0.1), (p[0], p[1], BR_U - 0.05), 0.08, 0.08)
    # beams and arches along each kerb line, joining the column heads
    for sg in (-1, 1):
        for i in range(len(BR_LINES) - 1):
            p, q = bp(BR_LINES[i], KO[(BR_LINES[i], sg)]), bp(BR_LINES[i + 1], KO[(BR_LINES[i + 1], sg)])
            beam(STEEL, (p.x, p.y, BR_S + 0.25), (q.x, q.y, BR_S + 0.25), 0.3, 0.4)
            dd = (q - p).normalized()
            rib(arch_pts(p + dd * 0.25, q - dd * 0.25, BR_S + 0.45, BR_S + 0.45, BR_U - 0.1, n=8), w=0.14, h=0.26)
    # cross girders and the steel soffit between the outer girders
    t = -22.0
    while t < 26.0:
        cmin = max(BR_LINES[0], (o_s - BR_RH * t) / BR_NH)
        cmax = min(BR_LINES[-1], (o_n - BR_RH * t) / BR_NH)
        if cmax - cmin > 0.6:
            p = B(BR_O[0] + BR_N[0] * cmin + BR_R[0] * t, BR_O[1] + BR_N[1] * cmin + BR_R[1] * t)
            q = B(BR_O[0] + BR_N[0] * cmax + BR_R[0] * t, BR_O[1] + BR_N[1] * cmax + BR_R[1] * t)
            beam(STEEL_DK, (p.x, p.y, BR_U - 0.12), (q.x, q.y, BR_U - 0.12), 0.18, 0.26)
        t += 1.6
    para(STEEL_DK, BR_LINES[0], BR_LINES[-1], o_n, o_s, BR_U + 0.02, BR_U + 0.1)
    # abutments: dark brick walls behind both footways, stone string course, piers with stone caps
    for (face, back) in ((BR_ON, BR_ON - 1.5), (BR_OS, BR_OS + 1.4)):
        gs = [ground(*gp(c, face)) for c in (-5.6, 0.0, 5.6)]
        z0 = min(gs) - 0.6
        s = 1.0 if back > face else -1.0
        para(BRICK_DK, -5.6, 5.6, face, back, z0, BR_U + 0.1)
        para(STONE, -5.7, 5.7, face - s * 0.12, face + s * 0.3, BR_U - 0.3, BR_U - 0.05)
        para(STONE, -5.7, 5.7, face - s * 0.1, face + s * 0.3, z0, min(gs) + 0.35)
        for c in (-6.3, 6.3):
            para(BRICK_DK, c - 0.7, c + 0.7, face - s * 0.15, back, z0, 15.0)
            para(STONE, c - 0.82, c + 0.82, face - s * 0.27, back + s * 0.12, 15.0, 15.28)
            para(STONE, c - 0.78, c + 0.78, face - s * 0.23, back + s * 0.08, BR_U - 0.3, BR_U - 0.05)
    # 15'6" warning signs on both approaches, facing oncoming traffic
    for (hp, hd, side) in (((-1250.0, 672.0), (0.891, 0.454), -1.0), ((-1206.5, 690.95), (0.952, 0.305), 1.0)):
        sn = (-hd[1], hd[0])        # south of the road direction
        gx, gz = hp[0] + sn[0] * 4.8 * side, hp[1] + sn[1] * 4.8 * side
        face = BV(-hd[0], -hd[1]) if side < 0 else BV(hd[0], hd[1])
        sign_post(B(gx, gz), face, ground(gx, gz), ("15'6\"", "4.7 m"))
    return cols


# ------------------------------------------------------------------------------------ the retaining wall

def retaining_wall():
    ORIGIN[:] = (-1330.0, 620.0)
    hs = high_street()
    # sample the centre line every metre from x -1352 to -1313
    seg = []
    for i in range(len(hs) - 1):
        a, b = hs[i], hs[i + 1]
        seg.append((a, b))
    samples = []
    for (a, b) in seg:
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(L))
        for k in range(n):
            t = k / n
            x = a[0] + (b[0] - a[0]) * t
            z = a[1] + (b[1] - a[1]) * t
            if -1352.0 <= x <= -1313.0:
                d = norm2((b[0] - a[0], b[1] - a[1]))
                samples.append((x, z, d, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t))
    face, back, base, top = [], [], [], []
    for (x, z, d, old, new) in samples:
        s = (-d[1], d[0])           # south-west of the road
        face.append((x + s[0] * 3.45, z + s[1] * 3.45))
        back.append((x + s[0] * 4.1, z + s[1] * 4.1))
        base.append(min(old, new) - 0.35)
        gb = ground(x + s[0] * 6.0, z + s[1] * 6.0)
        top.append(max(new + 2.9, gb + 0.9))
    # smooth the top so the coping runs in long straight falls
    sm = top[:]
    for i in range(len(top)):
        w = top[max(0, i - 2):i + 3]
        sm[i] = sum(w) / len(w)
    top = sm
    for i in range(len(face) - 1):
        f0, f1, b0, b1 = B(*face[i]), B(*face[i + 1]), B(*back[i]), B(*back[i + 1])
        solid(BRICK_DK, [(f0.x, f0.y, base[i]), (f1.x, f1.y, base[i + 1]), (b1.x, b1.y, base[i + 1]), (b0.x, b0.y, base[i]),
                         (f0.x, f0.y, top[i]), (f1.x, f1.y, top[i + 1]), (b1.x, b1.y, top[i + 1]), (b0.x, b0.y, top[i])])
        # coping, a little proud both sides
        out = (f0 - b0).normalized() * 0.08
        solid(STONE, [(f0.x + out.x, f0.y + out.y, top[i]), (f1.x + out.x, f1.y + out.y, top[i + 1]),
                      (b1.x - out.x, b1.y - out.y, top[i + 1]), (b0.x - out.x, b0.y - out.y, top[i]),
                      (f0.x + out.x, f0.y + out.y, top[i] + 0.16), (f1.x + out.x, f1.y + out.y, top[i + 1] + 0.16),
                      (b1.x - out.x, b1.y - out.y, top[i + 1] + 0.16), (b0.x - out.x, b0.y - out.y, top[i] + 0.16)])
    # buttress piers every 4.5 m with sloped stone caps, and a plinth course
    for i in range(0, len(face) - 1, 5):
        j = min(i + 1, len(face) - 1)
        f0, f1 = B(*face[i]), B(*face[j])
        A = (f1 - f0).normalized()
        F = (B(*face[i]) - B(*back[i])).normalized()
        fr = Fr(f0, A, F)
        # (proud by no more than 0.2 m: the wall face stands 0.2 m behind the High Street kerb)
        fr.box(BRICK_DK, -0.32, 0.32, 0.0, 0.17, base[i], top[i] - 0.3)
        fr.box(STONE, -0.38, 0.38, 0.0, 0.2, top[i] - 0.3, top[i] - 0.18)
    for i in range(len(face) - 1):
        f0, f1 = B(*face[i]), B(*face[i + 1])
        F = (B(*face[i]) - B(*back[i])).normalized()
        A = (f1 - f0)
        L = A.length
        fr = Fr(f0, A.normalized(), F)
        zr0 = samples[i][4] + 0.55
        zr1 = samples[i + 1][4] + 0.55
        fr.box(BRICK_DK, 0, L + 0.02, 0.0, 0.08, base[i], zr0, base[i + 1], zr1)
    # black railings on the coping
    pts = [B(*((face[i][0] + back[i][0]) * 0.5, (face[i][1] + back[i][1]) * 0.5)) for i in range(0, len(face), 3)]
    tops = [top[i] + 0.16 for i in range(0, len(face), 3)]
    railing(pts, lambda i: tops[i], post=2.4, bar=0.16, h=1.15)
    ring = face + list(reversed(back))
    return {"ring": ring, "lo": min(base), "hi": max(top) + 1.3}


# ------------------------------------------------------------------------------------------ the warehouse

def warehouse():
    ORIGIN[:] = (-1329.0, 637.0)
    fr = frame((-1337.3, 626.4), (-1316.6, 643.0), (-1320.0, 628.0))   # front to the north-east, u from the east end
    L, D = fr.L, 8.4
    z0, ZE, rise = 4.6, 14.6, 2.3
    fr.box(STOCK, 0, L, -D, 0, z0, ZE)
    gable_wall(STOCK, fr, 0.0, 0.3, -D, 0.0, ZE, ZE + rise)
    gable_wall(STOCK, fr, L - 0.3, 0.3, -D, 0.0, ZE, ZE + rise)
    gable_roof(SLATE, fr, 0, L, -D, 0, ZE, rise, ov=0.3, xo=0.25)
    fr.box(STOCK, 0, L, 0.0, 0.12, ZE - 0.35, ZE)                       # eaves course
    for z in (8.0, 11.3):
        fr.box(RED, 0, L, 0.0, 0.05, z, z + 0.25)
    fr.box(BRICK_DK, 0, L, 0.0, 0.06, z0, 5.5)
    nb = 9
    for i in range(nb):
        u = L * (i + 0.5) / nb
        if i == 4:
            for z in (5.7, 8.5, 11.8):
                fr.box("#3b2a1e", u - 0.7, u + 0.7, 0.0, 0.05, z, z + 2.2)
                fr.box(RED, u - 0.85, u + 0.85, 0.0, 0.06, z + 2.2, z + 2.45)
                fr.box("#2b2d2f", u - 0.75, u + 0.75, 0.0, 0.1, z - 0.08, z)
            fr.box("#2b2d2f", u - 0.12, u + 0.12, 0.0, 1.0, 14.15, 14.4)    # hoist beam
            continue
        for z in (5.8, 8.6, 11.9):
            window(fr, u, z, 1.15, 1.75, fk="#e8e4d8", bars=(1, 2), sill=STONE, lintel=RED)
    # faded painted company sign along the top storey (invented name)
    uc = L * 4.5 / nb
    fr.box("#6e5c48", 1.0, uc - 1.0, 0.0, 0.012, 13.85, 14.35)
    fr.box("#6e5c48", uc + 1.0, L - 1.0, 0.0, 0.012, 13.85, 14.35)
    text("#d6cdb6", "HOLLIER BROS.", fr, (1.0 + uc - 1.0) * 0.5, 13.93, 0.36, d=0.02, width=uc - 3.0)
    text("#d6cdb6", "CORN & SEED MERCHANTS", fr, (uc + L) * 0.5, 13.93, 0.36, d=0.02, width=L - uc - 3.0)
    # the east gable end, towards the junction: windows and the big painted sign
    ef = frame((-1316.6, 643.0), (-1321.4, 649.6), (-1305.0, 646.0))
    E = ef.L
    fr2 = ef
    fr2.box(RED, 0, E, 0.0, 0.05, 8.0, 8.25)
    for u in (E * 0.28, E * 0.72):
        window(fr2, u, 5.8, 1.1, 1.7, fk="#e8e4d8", bars=(1, 2), sill=STONE, lintel=RED)
    fr2.box("#5a4a3a", 0.6, E - 0.6, 0.0, 0.012, 9.0, 14.3)
    text("#d9d0b8", "HOLLIER", fr2, E * 0.5, 12.85, 1.0, d=0.02, width=E - 1.6)
    text("#d9d0b8", "BROS.", fr2, E * 0.5, 11.45, 0.9, d=0.02, width=E - 2.0)
    text("#cfc6ae", "CORN & SEED", fr2, E * 0.5, 10.3, 0.6, d=0.02, width=E - 1.6)
    text("#cfc6ae", "MERCHANTS", fr2, E * 0.5, 9.4, 0.6, d=0.02, width=E - 1.6)
    # the west end and the back: a few windows
    wf = frame((-1337.3, 626.4), (-1342.8, 632.8), (-1345.0, 625.0))
    for u in (wf.L * 0.3, wf.L * 0.7):
        for z in (8.6, 11.9):
            window(wf, u, z, 1.1, 1.7, fk="#e8e4d8", bars=(1, 2), sill=STONE, lintel=RED)
    bf = frame((-1342.8, 632.8), (-1321.4, 649.6), (-1335.0, 645.0))
    for i in range(6):
        window(bf, bf.L * (i + 0.5) / 6, 11.9, 1.1, 1.6, fk="#e8e4d8", bars=(1, 1), sill=STONE)
    for u in (L * 0.2, L * 0.5, L * 0.8):
        chimney(fr, u, -D * 0.5, ZE + rise - 1.0, ZE + rise + 1.3)
    ring = [(-1337.3, 626.4), (-1316.6, 643.0), (-1321.4, 649.6), (-1342.8, 632.8)]
    return {"ring": ring, "lo": z0, "hi": ZE + rise}


# ------------------------------------------------------------------------- the painted-sign corner building

def instruments():
    ORIGIN[:] = (-1316.8, 647.8)
    fr = frame((-1316.4, 642.5), (-1311.9, 646.3), (-1310.0, 640.0))    # north-east front
    W = fr.L + 1.2
    D = 8.2
    z0, ZE = 3.1, 13.0
    # extend the frame 1.2 m past the jog in the mapped corner
    east_end = (fr.at(fr.L) - B(-1311.9, 646.3)).length < 0.01
    u0 = 0.0 if east_end else -1.2
    u1 = fr.L + 1.2 if east_end else fr.L
    fr.box(STOCK, u0, u1, -D, 0, z0, ZE)
    hip_roof(SLATE, fr, u0, u1, -D, 0, ZE, 2.0, ov=0.3)
    for z in (6.3, 9.5, 12.6):
        fr.box(RED, u0, u1, 0.0, 0.05, z, z + 0.3)
    fr.box(RED, u0 - 0.05, u1 + 0.05, -D - 0.05, 0.05, ZE - 0.3, ZE)
    for u in (u0 + 0.25, u1 - 0.25):
        fr.box(RED, u - 0.25, u + 0.25, 0.0, 0.05, z0, ZE)
    for i in range(2):
        u = u0 + (u1 - u0) * (i + 0.5) / 2
        for z in (4.3, 7.2, 10.4):
            window(fr, u, z, 1.15, 1.7, fk="#e8e4d8", bars=(1, 2), sill=STONE, lintel=RED)
    # south-east side: towards St Margaret's Banks, Nags Head Lane and the pub
    corner = fr.at(u1) if east_end else fr.at(u0)
    se = fr_from_dir(corner, fr.A if east_end else -fr.A)
    # se frame: u along the side wall; pick P so u runs from the front corner back
    if se.A.dot(-fr.F) < 0:
        se.P = corner + (-fr.F) * D
    se.L = D
    for u in (se.L * 0.2, se.L * 0.5, se.L * 0.8):
        window(se, u, 4.3, 1.1, 1.6, fk="#e8e4d8", bars=(1, 2), sill=STONE, lintel=RED)
    for z in (6.3, 12.6):
        se.box(RED, 0, se.L, 0.0, 0.05, z, z + 0.3)
    se.box("#34415a", 0.5, se.L - 0.5, 0.0, 0.012, 7.0, 12.4)
    se.box("#2a3449", 0.5, se.L - 0.5, 0.012, 0.016, 7.0, 7.12)
    text("#dedbd0", "ALDOUS & PENROSE", se, se.L * 0.5, 11.25, 0.55, d=0.02, width=se.L - 1.4)
    text("#e4e1d6", "NAUTICAL", se, se.L * 0.5, 9.7, 0.85, d=0.02, width=se.L - 1.6)
    text("#e4e1d6", "INSTRUMENTS", se, se.L * 0.5, 8.1, 0.85, d=0.02, width=se.L - 1.2)
    chimney(fr, (u0 + u1) * 0.5, -D + 0.8, ZE + 0.8, ZE + 2.6)
    # blue cycle route sign on the corner
    # (on the wall: the mapped corner stands at the edge of St Margaret's Banks, with no room for a post)
    uc = (u1 - 0.9) if east_end else (u0 + 0.9)
    g = ground(-1312.4, 645.6)
    fr.box("#8c8f92", uc - 0.04, uc + 0.04, 0.0, 0.1, g + 2.2, g + 2.85)
    fr.box("#1f5aa6", uc - 0.5, uc + 0.5, 0.1, 0.13, g + 2.3, g + 2.75)
    text("#f4f4f0", "Maidstone", fr, uc, g + 2.42, 0.2, d=0.135, width=0.85)
    ring = [(-1316.6, 643.0), (-1316.4, 642.5), (-1311.9, 646.3), (-1312.9, 647.6), (-1317.2, 653.1), (-1321.7, 650.0), (-1321.4, 649.6)]
    return {"ring": ring, "lo": z0, "hi": ZE + 2.0}


# ------------------------------------------------------------------------------------------- the Nags Head

def nags_head():
    ORIGIN[:] = (-1299.5, 665.0)
    N, Wc, E = (-1296.9, 655.2), (-1307.5, 671.6), (-1291.1, 659.0)
    fr = frame(Wc, N, (-1312.0, 662.0))                  # front to Nags Head Lane
    L, D = fr.L, 6.9
    n_at0 = (fr.at(0) - B(*N)).length < 0.05

    def un(x):                                          # u of a point x metres from the north corner
        return x if n_at0 else L - x

    z0, FF, ZE = 3.3, 5.2, 11.1
    fr.box(BOARD, 0, L, -D, 0, FF, ZE)
    fr.box("#1c1d1f", 0, L, -D, 0.04, z0, FF)            # black plinth
    hip_roof(SLATE, fr, 0, L, -D, 0, ZE, 2.4, ov=0.35)
    fr.box("#f1f0ec", 0, L, 0.0, 0.14, ZE - 0.3, ZE)     # eaves board
    for u in (0.08, L - 0.08):
        fr.box("#f1f0ec", u - 0.1, u + 0.1, 0.0, 0.1, FF, ZE)     # corner boards
    # ground floor from the north corner: door, big windows, doors, black pilasters
    fascia = (0.0, 14.5)
    for (x, kind, w) in ((1.1, "door", 1.3), (3.9, "win", 2.6), (6.7, "door", 1.2), (9.0, "win", 2.2),
                         (11.9, "win", 2.2), (15.6, "small", 1.1), (17.6, "door", 1.0)):
        u = un(x)
        if kind == "door":
            fr.box("#141516", u - w / 2, u + w / 2, 0.0, 0.05, FF, FF + 2.3)
            fr.box("#2a2a2a", u - w / 2 - 0.12, u + w / 2 + 0.12, 0.0, 0.09, FF + 2.3, FF + 2.6)
            fr.box("#c9a227", u - 0.04, u + 0.04, 0.05, 0.07, FF + 1.0, FF + 1.15)
        elif kind == "win":
            window(fr, u, FF + 0.55, w, 1.85, fk="#141516", bars=(3, 1))
            fr.box("#141516", u - w / 2 - 0.15, u + w / 2 + 0.15, 0.0, 0.12, FF, FF + 0.55)
        else:
            window(fr, u, FF + 0.9, w, 1.4, fk="#141516", bars=(1, 1), sill="#141516")
        for s in (-1, 1):
            fr.box("#141516", u + s * (w / 2 + 0.2) - 0.08, u + s * (w / 2 + 0.2) + 0.08, 0.0, 0.12, FF, FF + 2.6)
    ua, ub = sorted((un(fascia[0]), un(fascia[1])))
    fr.box("#17191b", ua, ub, 0.0, 0.2, FF + 2.6, FF + 3.15)
    fr.box("#101112", ua, ub, 0.0, 0.28, FF + 3.15, FF + 3.27)
    text("#c9a227", "THE NAGS HEAD", fr, un(7.2), FF + 2.72, 0.34, d=0.205, width=9.0)
    # first floor sashes
    for i in range(6):
        u = un(1.8 + i * 3.0)
        window(fr, u, 8.85, 1.0, 1.5, fk="#141516", bars=(1, 2), sill="#f1f0ec")
    # north-east side towards the High Street
    nf = frame(N, E, (-1290.0, 650.0))
    M = nf.L
    nb0 = (nf.at(0) - B(*N)).length < 0.05

    def vn(x):
        return x if nb0 else M - x

    nf.box("#1c1d1f", 0, M, 0.0, 0.04, z0, FF)
    window(nf, vn(2.0), FF + 0.55, 2.2, 1.85, fk="#141516", bars=(2, 1))
    nf.box("#141516", vn(4.9) - 0.6, vn(4.9) + 0.6, 0.0, 0.05, FF, FF + 2.3)
    va, vb = sorted((vn(0.0), vn(M)))
    nf.box("#17191b", va, vb, 0.0, 0.2, FF + 2.6, FF + 3.15)
    nf.box("#101112", va, vb, 0.0, 0.28, FF + 3.15, FF + 3.27)
    text("#c9a227", "THE NAGS HEAD", nf, M * 0.5, FF + 2.74, 0.3, d=0.205, width=M - 1.0)
    for x in (1.8, 5.0):
        window(nf, vn(x), 8.85, 1.0, 1.5, fk="#141516", bars=(1, 2), sill="#f1f0ec")
    # rear: plain boards, a couple of windows, single-storey back range to the south point
    bk = frame(E, (-1298.5, 677.6), (-1288.0, 670.0))
    for x in (0.25, 0.6):
        window(bk, bk.L * x, 8.85, 0.9, 1.3, fk="#141516", bars=(1, 1))
    prism(BOARD, [B(-1302.1, 675.0), B(-1298.5, 677.6), B(-1295.7, 667.2), B(-1300.5, 671.0)], FF, FF + 2.9)
    prism(SLATE, [B(-1302.1, 675.0), B(-1298.5, 677.6), B(-1295.7, 667.2), B(-1300.5, 671.0)], FF + 2.9, FF + 3.05)
    # chimneys
    chimney(fr, un(2.5), -D * 0.5, ZE + 1.0, ZE + 3.3, pots=2)
    chimney(fr, un(L - 2.5), -D * 0.5, ZE + 1.0, ZE + 3.3, pots=3)
    # hanging sign on a bracket at the north corner, two-sided
    c = B(*N)
    out = (fr.F + nf.F).normalized()
    a3 = (c.x, c.y, 8.6)
    tip = c + out * 1.15
    beam(IRON, a3, (tip.x, tip.y, 8.6), 0.06, 0.06)
    beam(IRON, (c.x, c.y, 8.05), (tip.x - out.x * 0.5, tip.y - out.y * 0.5, 8.58), 0.04, 0.04)
    sp = c + out * 0.75
    side = Vector((-out.y, out.x))
    for s in (1.0, -1.0):
        sf = fr_from_dir(sp, side * s)
        sf.box("#141414", -0.42, 0.42, -0.04, 0.0, 7.15, 8.45)
        sf.box("#6b7f52", -0.34, 0.34, 0.0, 0.01, 7.27, 8.33)
        sf.box("#d8cdb0", -0.12, 0.16, 0.01, 0.015, 7.55, 8.0)        # the painted horse's head, very simply
        sf.box("#d8cdb0", -0.2, 0.02, 0.01, 0.015, 7.85, 8.1)
        text("#c9a227", "NAGS HEAD", sf, 0.0, 7.32, 0.11, d=0.016, width=0.62)
    # hanging baskets under the fascia
    for x in (2.4, 5.5, 10.4, 13.4):
        q = fr.at(un(x), 0.45)
        cyl("#4f7a34", q.x, q.y, FF + 2.15, 0.35, 0.28, 8, r_top=0.3)
        cyl("#c2477a", q.x, q.y, FF + 2.5, 0.12, 0.26, 8)
        beam(IRON, (q.x, q.y, FF + 2.5), (q.x, q.y, FF + 2.62), 0.02, 0.02)
    # raised pavement along the lane front, with a black railing on its edge
    gN, gW = ground(*N), ground(*Wc)
    top_n, top_far = max(gN + 0.9, 4.6), FF - 0.05
    run = 12.5
    ra, rb = un(0.0), un(run)
    za, zb = (top_n, top_far) if ra < rb else (top_far, top_n)
    fr.box("ch_paving", min(ra, rb), max(ra, rb), 0.0, 1.8, z0 - 0.2, za, z0 - 0.2, zb)
    fr.box(STONE, min(ra, rb), max(ra, rb), 1.65, 1.85, z0 - 0.2, za + 0.08, z0 - 0.2, zb + 0.08)
    pts = [fr.at(un(x), 1.72) for x in (0.0, run * 0.25, run * 0.5, run * 0.75, run)]
    zs = [top_n + (top_far - top_n) * x / run + 0.08 for x in (0.0, run * 0.25, run * 0.5, run * 0.75, run)]
    railing(pts, lambda i: zs[i], post=1.6, h=1.0)
    # and round the corner along the High Street side, where the floor stands highest over the pavement
    na, nb = (vn(0.0), vn(M - 0.8))
    nf.box("ch_paving", min(na, nb), max(na, nb), 0.0, 1.6, z0 - 0.2, top_n)
    nf.box(STONE, min(na, nb), max(na, nb), 1.45, 1.65, z0 - 0.2, top_n + 0.08)
    railing([nf.at(vn(0.0), 1.52), nf.at(vn(M - 0.8), 1.52)], lambda i: top_n + 0.08, post=1.6, h=1.0)
    ring = [(-1307.5, 671.6), (-1302.2, 663.3), (-1300.4, 660.6), (-1296.9, 655.2), (-1291.1, 659.0), (-1294.3, 664.6),
            (-1295.4, 666.5), (-1295.7, 667.2), (-1298.5, 677.6), (-1302.1, 675.0), (-1300.5, 671.0), (-1302.4, 670.0),
            (-1304.8, 673.6)]
    return {"ring": ring, "lo": z0, "hi": ZE + 2.4}


# ---------------------------------------------------------------------------------------------- the flats

FLATS = [(-1282.7, 646.6), (-1284.3, 645.4), (-1288.2, 642.5), (-1299.8, 633.6), (-1307.9, 627.8), (-1305.8, 624.9),
         (-1304.9, 623.9), (-1303.4, 621.6), (-1295.3, 627.4), (-1289.3, 631.6), (-1283.2, 623.0), (-1293.1, 608.4),
         (-1288.3, 607.1), (-1279.4, 618.2), (-1270.1, 629.9), (-1272.0, 632.4), (-1280.4, 643.7)]


def flats():
    ORIGIN[:] = (-1290.0, 630.0)
    z0, top = 2.0, 14.8
    prism(RENDER, [B(*p) for p in FLATS], z0, top)
    prism("#d4d0c6", [B(*p) for p in FLATS], top, top + 0.45)
    floors = (2.6, 5.6, 8.6, 11.6)
    for (g0, g1, hint) in (((-1307.9, 627.8), (-1299.8, 633.6), (-1305.0, 640.0)),
                           ((-1299.8, 633.6), (-1282.7, 646.6), (-1295.0, 648.0))):
        fr = frame(g0, g1, hint)
        fr.P = fr.P + fr.F * 0.1          # the mapped front kinks slightly: keep everything proud of it
        L = fr.L
        nb = max(2, int(L / 3.3))
        bw = L / nb
        for i in range(nb):
            u = bw * (i + 0.5)
            brick = i % 3 == 1
            if brick:
                fr.box(STOCK, u - bw / 2 + 0.05, u + bw / 2 - 0.05, -0.12, 0.0, z0, top + 0.45)
            else:
                fr.box(RENDER, u - bw / 2, u + bw / 2, -0.12, -0.01, z0, top)
            for k, z in enumerate(floors):
                if k == 0:
                    if i == nb // 2:
                        fr.box("#3d4246", u - 0.7, u + 0.7, 0.0, 0.09, 2.5, 4.8)
                        fr.box("#5c6266", u - 1.1, u + 1.1, 0.0, 1.2, 4.8, 4.95)
                    else:
                        window(fr, u, z + 0.5, 1.6, 1.6, fk="#3d4246", bars=(0, 0), t=0.06)
                    continue
                balcony = (i % 2 == 0)
                if balcony:
                    window(fr, u, z, 1.5, 2.2, fk="#3d4246", bars=(1, 0), t=0.06)
                    fr.box("#cfcac0", u - 1.3, u + 1.3, 0.0, 1.35, z - 0.18, z - 0.02)
                    fr.box("#a6bcc4", u - 1.3, u + 1.3, 1.29, 1.35, z - 0.02, z + 1.05)
                    for s in (-1, 1):
                        fr.box("#a6bcc4", u + s * 1.3 - 0.03, u + s * 1.3 + 0.03, 0.0, 1.35, z - 0.02, z + 1.05)
                    fr.box("#5a5f63", u - 1.32, u + 1.32, 1.27, 1.37, z + 1.05, z + 1.1)
                else:
                    window(fr, u, z + 0.5, 1.6, 1.6, fk="#3d4246", bars=(0, 0), t=0.06)
        fr.box(STOCK, 0, L, 0.0, 0.05, z0, 2.5)
    # the long north-east side towards the railway
    bf = frame((-1288.3, 607.1), (-1270.1, 629.9), (-1270.0, 610.0))
    for i in range(int(bf.L / 3.6)):
        u = 1.8 + i * 3.6
        for z in (8.9, 11.9):
            window(bf, u, z, 1.4, 1.5, fk="#3d4246", bars=(0, 0), t=0.06)
    return {"ring": FLATS, "lo": z0, "hi": top + 0.45}


# -------------------------------------------------------------------------------------------------- main

MODELS = {
    "hs_rail_bridge": (bridge, (-0.9, 0.55, 0.25), 0.75),
    "hs_retaining_wall": (retaining_wall, (0.3, 0.9, 0.35), 0.8),
    "hs_warehouse": (warehouse, (0.75, 0.75, 0.35), 0.85),
    "hs_instruments": (instruments, (0.9, -0.2, 0.3), 0.9),
    "hs_nags_head": (nags_head, (-0.9, 0.25, 0.3), 0.85),
    "hs_flats": (flats, (-0.6, -0.8, 0.4), 0.85),
}

if __name__ == "__main__":
    only = [s for s in os.environ.get("HS_ONLY", "").split(",") if s]
    out = []
    meta = {}
    for name, (fn, cam, zoom) in MODELS.items():
        if only and name not in only:
            continue
        try:
            reset()
            info = fn()
            out.append(finish(name, cam=cam, lens=40, zoom=zoom))
            meta[name] = {"origin": list(ORIGIN), "info": info}
        except Exception:
            out.append(name + " FAILED\n" + traceback.format_exc())
    mp = os.path.join(kit.HERE, "hs_models_meta.json")
    old = {}
    if os.path.exists(mp):
        try:
            old = json.load(open(mp))
        except Exception:
            old = {}
    old.update(meta)
    with open(mp, "w") as f:
        json.dump(old, f, indent=1)
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
