# St John the Divine, Railway Street, Chatham (1820-21, Sir Robert Smirke): a plain Greek-revival
# Commissioners' church. A long galleried box of grey Kentish rag with pale stone dressings: corner piers,
# plinth, gallery-level string course and a deep cornice; seven bays down each side with square lower
# windows and tall round-headed gallery windows above. The north end is a projecting stone frontispiece
# with four giant pilasters, entablature and a full pediment, a great round-headed window over the main
# door. Low-pitched slate roof with a SMALL square bell turret near the south end (the Gemini render's tall
# tower is wrong), and a small stone porch on the Railway Street (east) side.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_st_john_divine.py
#      (log: tools/blender/st_john_divine.log)
# Modelled in the old box builder's kit frame (scripts/lm_chatham.gd _st_johns): local x = kit u (along the
# church, north end at -x), local y = -kit v (east side at +y). It is then turned into world axes:
# Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, gable_roof, gable_end, finish, reset

LOG = os.path.join(kit.HERE, "st_john_divine.log")
EXTRA = os.environ.get("SJ_EXTRA", "")

OX, OZ, Y0 = -520.8, 856.3, 9.6
AXG = Vector((-0.521, 0.853)).normalized()          # kit u axis in game (x, z)
AYG = Vector((-AXG.y, AXG.x))                        # kit v axis in game (x, z)
TURN = math.atan2(-AXG.y, AXG.x)                     # local -> Blender world turn

WALL, DRESS, PIL = "ch_rag", "ch_greystone", "ch_ashlar_lt"
SLATE, GLASS, FRAME, DOOR, DARK, LEAD = "ch_slate", "glass", "#e4e0d4", "#3b2a22", "#2a2826", "#6b6e72"
STEP = "ch_conc"

H = 12.6                     # top of the cornice (mapped wall top 22.2 m = 9.9 ground + 12.3)
RISE = 2.7                   # main roof rise (mapped roof top 24.9 m)
U0, U1 = -16.6, 19.2         # body north and south wall faces (kit u)
V0, V1 = -10.8, 11.3         # body east and west wall faces (kit v)
VC = (V0 + V1) / 2
PU = -19.7                   # face of the north frontispiece
PW = 9.0                     # half width of the frontispiece
BAYS = [1.3 + (i - 3) * 4.5 for i in range(7)]
# The LIDAR ground rises from about 0.3 m above Y0 at the north front to 2.2 m at the south-west corner,
# so the body stands on a tall stone plinth and its lower windows sit above the highest ground.
PL = 2.4                     # top of the body plinth
LZ = 2.95                    # bottom of the lower (square) windows
LH = 1.75                    # their height
PORCH_U = BAYS[2]


def L(u, v):
    return Vector((u, -v))


class Edge:
    """A wall face from a to b (local plan); its outward normal is to the right of a->b."""
    def __init__(self, a, b):
        self.a, self.b = a, b
        self.len = (b - a).length
        self.d = (b - a).normalized()
        self.n = Vector((self.d.y, -self.d.x))
        self.rot = math.atan2(self.d.y, self.d.x)

    def t(self, p):
        return (p - self.a).dot(self.d)

    def p(self, t, off):
        return self.a + self.d * t + self.n * off

    def p3(self, t, off, z):
        q = self.p(t, off)
        return (q.x, q.y, z)

    def box(self, key, t, off, z0, sx, sy, sz):
        c = self.p(t, off)
        return box(key, c.x, c.y, z0, sx, sy, sz, self.rot)

    def quad(self, key, t, off, z0, w, h):
        p0, p1 = self.p(t - w / 2, off), self.p(t + w / 2, off)
        return poly(key, [(p0.x, p0.y, z0), (p1.x, p1.y, z0), (p1.x, p1.y, z0 + h), (p0.x, p0.y, z0 + h)], [(0, 1, 2, 3)])

    def fan(self, key, t, off, zc, r, segs=8):
        c = self.p(t, off)
        v = [(c.x, c.y, zc)]
        for i in range(segs + 1):
            a = math.pi * i / segs
            q = c + self.d * (math.cos(a) * r)
            v.append((q.x, q.y, zc + math.sin(a) * r))
        return poly(key, v, [(0, i, i + 1) for i in range(1, segs + 1)])

    def ring(self, key, t, off, zc, r0, r1, segs=8):
        c = self.p(t, off)
        v = []
        for i in range(segs + 1):
            a = math.pi * i / segs
            for r in (r0, r1):
                q = c + self.d * (math.cos(a) * r)
                v.append((q.x, q.y, zc + math.sin(a) * r))
        return poly(key, v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(segs)])

    def gable(self, key, t, w, z0, rise, off0, off1):
        p0, p1, pm = self.p(t - w / 2, off0), self.p(t + w / 2, off0), self.p(t, off0)
        q0, q1, qm = self.p(t - w / 2, off1), self.p(t + w / 2, off1), self.p(t, off1)
        v = [(p0.x, p0.y, z0), (p1.x, p1.y, z0), (pm.x, pm.y, z0 + rise),
             (q0.x, q0.y, z0), (q1.x, q1.y, z0), (qm.x, qm.y, z0 + rise)]
        # p-side is the back (off0 < off1): faces wound outward
        return poly(key, v, [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])


def rect_window(e, t, z0, w, h, o=0.0):
    e.quad(DRESS, t, 0.02 + o, z0 - 0.12, w + 0.36, h + 0.24)          # plain stone architrave
    e.quad(GLASS, t, 0.04 + o, z0, w, h)
    e.box(FRAME, t, 0.06 + o, z0, 0.06, 0.05, h)                      # glazing bars
    e.box(FRAME, t, 0.06 + o, z0 + h * 0.5, w, 0.05, 0.06)
    e.box(DRESS, t, 0.1 + o, z0 - 0.26, w + 0.6, 0.22, 0.16)          # sill


def arch_window(e, t, z0, w, h, o=0.0, bars=2):
    """Round-headed window: rectangle w x h from z0, semicircular head above."""
    r = w / 2
    e.quad(DRESS, t, 0.02 + o, z0 - 0.12, w + 0.36, h + 0.12)
    e.ring(DRESS, t, 0.02 + o, z0 + h, r - 0.01, r + 0.18, 8)
    e.quad(GLASS, t, 0.04 + o, z0, w, h)
    e.fan(GLASS, t, 0.04 + o, z0 + h, r, 8)
    for i in range(bars):
        tt = t - w / 2 + w * (i + 1) / (bars + 1)
        e.box(FRAME, tt, 0.06 + o, z0, 0.06, 0.05, h + math.sqrt(max(0.0, r * r - (tt - t) ** 2)) - 0.02)
    for zz in (z0 + h * 0.36, z0 + h * 0.72, z0 + h - 0.02):
        e.box(FRAME, t, 0.06 + o, zz, w, 0.05, 0.06)
    e.box(DRESS, t, 0.12 + o, z0 + h + r + 0.02, 0.36, 0.2, 0.3)       # keystone
    e.box(DRESS, t, 0.1 + o, z0 - 0.26, w + 0.6, 0.22, 0.16)          # sill


def door(e, t, z0, w, h, o=0.0):
    r = w / 2
    e.quad(DRESS, t, 0.03 + o, z0, w + 0.8, h + 0.1)                  # architrave
    e.ring(DRESS, t, 0.03 + o, z0 + h, r - 0.01, r + 0.4, 8)
    e.quad(DOOR, t, 0.06 + o, z0, w, h)
    e.fan(GLASS, t, 0.06 + o, z0 + h, r, 8)                           # fanlight
    e.box(DARK, t, 0.08 + o, z0, 0.05, 0.04, h)                       # meeting stiles
    e.box(DRESS, t, 0.14 + o, z0 + h + r + 0.15, 0.4, 0.28, 0.38)     # keystone


def bands(r, specs):
    """Horizontal stone bands round the outline `r` (list of local 2D points)."""
    for z0, z1, o in specs:
        kit.prism(DRESS, [tuple(p) for p in offset(r, o)], z0, z1)


def offset(r, d):
    n = len(r)
    out = []
    area = sum(r[i].x * r[(i + 1) % n].y - r[(i + 1) % n].x * r[i].y for i in range(n))
    s = 1.0 if area > 0 else -1.0
    for i in range(n):
        a, b, c = r[i - 1], r[(i) % n], r[(i + 1) % n]
        n1 = Vector(((b - a).y, -(b - a).x)).normalized() * s
        n2 = Vector(((c - b).y, -(c - b).x)).normalized() * s
        bis = (n1 + n2).normalized()
        out.append(b + bis * (d / max(0.35, bis.dot(n1))))
    return out


def turret():
    """Small square bell turret on the ridge near the south end."""
    c = L(16.3, VC)
    S = 3.4
    z0 = H + 0.4
    z1 = H + 4.2           # top of the plain lower stage (about 1.5 m clear of the ridge)
    z2 = z1 + 2.5          # top of the belfry stage
    box(DRESS, c.x, c.y, z0, S, S, z1 - z0)
    box(DRESS, c.x, c.y, z1 - 0.05, S + 0.3, S + 0.3, 0.3)            # band
    box(DRESS, c.x, c.y, z1 + 0.25, S - 0.1, S - 0.1, z2 - z1 - 0.25)
    for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        n = Vector((dx, dy))
        d = Vector((-dy, dx))
        a = c + n * ((S - 0.1) / 2) - d * ((S - 0.1) / 2)
        e = Edge(a, a + d * (S - 0.1))
        m = e.len / 2
        e.quad(DARK, m, 0.02, z1 + 0.5, 1.1, 1.1)                    # louvred belfry opening
        e.fan(DARK, m, 0.02, z1 + 1.6, 0.55, 8)
        e.ring(DRESS, m, 0.02, z1 + 1.6, 0.54, 0.72, 8)
        for k in range(4):
            e.box(LEAD, m, 0.04, z1 + 0.62 + k * 0.32, 1.1, 0.05, 0.08)
        e.box(DRESS, m, 0.08, z1 + 0.34, 1.5, 0.16, 0.16)            # sill
    # cornice, low pyramid cap, ball and cross
    box(DRESS, c.x, c.y, z2, S + 0.5, S + 0.5, 0.45)
    cap = [(c.x - S / 2 - 0.15, c.y - S / 2 - 0.15, z2 + 0.45), (c.x + S / 2 + 0.15, c.y - S / 2 - 0.15, z2 + 0.45),
           (c.x + S / 2 + 0.15, c.y + S / 2 + 0.15, z2 + 0.45), (c.x - S / 2 - 0.15, c.y + S / 2 + 0.15, z2 + 0.45),
           (c.x, c.y, z2 + 1.55)]
    poly(LEAD, cap, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)])
    cyl(LEAD, c.x, c.y, z2 + 1.5, 0.3, 0.16, 8)
    beam(DARK, (c.x, c.y, z2 + 1.8), (c.x, c.y, z2 + 2.9), 0.05, verts=6)
    beam(DARK, (c.x - 0.3, c.y, z2 + 2.5), (c.x + 0.3, c.y, z2 + 2.5), 0.05, verts=6)
    return z2 + 2.9


def build():
    log = []
    # ---- main body
    body = [L(U1, V0), L(U1, V1), L(U0, V1), L(U0, V0)]
    kit.prism(WALL, [tuple(p) for p in body], -0.2, H)
    bands(body, [(-0.2, PL, 0.12), (PL, PL + 0.15, 0.06), (5.3, 5.6, 0.1), (H - 1.15, H - 0.75, 0.06),
                 (H - 0.75, H - 0.35, 0.18), (H - 0.35, H, 0.36)])
    east = Edge(L(U1, V0), L(U0, V0))
    west = Edge(L(U0, V1), L(U1, V1))
    south = Edge(L(U1, V1), L(U1, V0))
    # corner piers (rusticated-looking full-height stone piers)
    for u, su in ((U0, 1), (U1, -1)):
        for v, sv in ((V0, 1), (V1, -1)):
            c = L(u + su * 0.7, v + sv * 0.7)
            box(DRESS, c.x, c.y, PL, 1.7, 1.7, H - 0.75 - PL)
    # side windows: square below the galleries, tall round-headed above
    for e in (east, west):
        for u in BAYS:
            t = e.t(L(u, V0 if e is east else V1))
            if not (e is east and u == PORCH_U):
                rect_window(e, t, LZ, 1.4, LH)
            arch_window(e, t, 6.3, 1.6, 3.4)
    # ---- south end: three bays, gable wall over the cornice with stone coping
    for v in (VC - 6.0, VC, VC + 6.0):
        t = south.t(L(U1, v))
        rect_window(south, t, LZ, 1.4, LH)
        arch_window(south, t, 6.3, 1.6, 3.4)
    gable_roof(SLATE, U0, U1, -V1, -V0, H, RISE, over=0.45, thick=0.18, xover=0.25)
    gable_end(WALL, U1 - 0.15, -V1, -V0, H, RISE - 0.05, t=0.3)
    gable_end(WALL, U0 + 0.15, -V1, -V0, H, RISE - 0.05, t=0.3)
    ym = -VC
    for y in (-V1 - 0.45, -V0 + 0.45):
        beam(DRESS, (U1 + 0.1, y, H - 0.05), (U1 + 0.1, ym, H + RISE + 0.1), 0.5, 0.3)
    # ---- north frontispiece: projecting stone block, giant pilasters, entablature and pediment
    pr = [L(U0 + 0.3, VC - PW), L(U0 + 0.3, VC + PW), L(PU, VC + PW), L(PU, VC - PW)]
    kit.prism(DRESS, [tuple(p) for p in pr], -0.2, H)
    bands(pr, [(-0.2, 0.9, 0.12), (H - 1.4, H - 0.75, 0.08), (H - 0.75, H - 0.35, 0.18), (H - 0.35, H, 0.4)])
    north = Edge(L(PU, VC - PW), L(PU, VC + PW))
    def nt(v):
        return north.t(L(PU, v))
    for v in (VC - 8.2, VC - 3.3, VC + 3.3, VC + 8.2):
        north.box(PIL, nt(v), 0.17, 0.9, 1.4, 0.34, H - 1.4 - 0.9 - 0.35)
        north.box(PIL, nt(v), 0.21, 0.9, 1.6, 0.42, 0.5)               # pilaster base
        north.box(PIL, nt(v), 0.21, H - 1.4 - 0.45, 1.6, 0.42, 0.45)    # capital
    # great round-headed window over the main door
    tc = nt(VC)
    w, r = 4.0, 2.0
    z0, h = 5.2, 3.0
    north.quad(DRESS, tc, 0.02, z0 - 0.15, w + 0.5, h + 0.15)
    north.ring(DRESS, tc, 0.02, z0 + h, r - 0.01, r + 0.3, 12)
    north.quad(GLASS, tc, 0.04, z0, w, h)
    north.fan(GLASS, tc, 0.04, z0 + h, r, 12)
    for k in (-1, 0, 1):
        north.box(FRAME, tc + k * 1.0, 0.07, z0, 0.1, 0.06, h)
    north.box(FRAME, tc, 0.07, z0 + h * 0.5, w, 0.06, 0.1)
    north.box(FRAME, tc, 0.07, z0 + h - 0.05, w, 0.06, 0.1)
    for k in range(1, 4):                                         # radial glazing bars in the head
        a = math.pi * k / 4
        p0 = north.p3(tc, 0.07, z0 + h)
        q = north.p(tc + math.cos(a) * (r - 0.05), 0.07)
        beam(FRAME, p0, (q.x, q.y, z0 + h + math.sin(a) * (r - 0.05)), 0.06, 0.06)
    north.box(DRESS, tc, 0.12, z0 - 0.35, w + 0.8, 0.26, 0.2)       # sill
    north.box(DRESS, tc, 0.18, z0 + h + r + 0.1, 0.5, 0.3, 0.4)     # keystone
    # main door with steps
    door(north, tc, 0.75, 1.9, 2.4)
    north.box(STEP, tc, 0.65, 0.0, 4.6, 1.3, 0.45)
    north.box(STEP, tc, 0.35, 0.45, 3.8, 0.7, 0.3)
    # outer bays of the frontispiece
    for v in (VC - 5.75, VC + 5.75):
        rect_window(north, nt(v), 2.1, 1.3, 1.9)
        arch_window(north, nt(v), 6.3, 1.4, 3.0)
    # pediment: stone triangle with raking cornices over the entablature
    PR = 2.8
    BACK = -(U0 - PU) - 0.2
    north.gable(DRESS, tc, 2 * PW, H, PR, BACK, 0.0)
    for s in (-1, 1):
        a3 = north.p3(tc + s * (PW + 0.45), 0.4, H - 0.05)
        b3 = north.p3(tc, 0.4, H + PR + 0.2)
        a3b = north.p3(tc + s * (PW + 0.45), BACK, H - 0.05)
        beam(DRESS, a3, b3, 0.55, 0.35)
        # raking top of the pediment roofed in lead back to the main roof
        bb = north.p3(tc, BACK, H + PR + 0.2)
        poly(LEAD, [a3, b3, bb, a3b], [(0, 1, 2, 3)] if s < 0 else [(3, 2, 1, 0)])
    # ---- east porch on Railway Street
    pe = Edge(L(PORCH_U + 2.3, V0 - 1.8), L(PORCH_U - 2.3, V0 - 1.8))
    pc = L(PORCH_U, V0 - 0.9)
    # the pavement here is 0.75-0.95 m above Y0, so the door sits at 1.2 with two steps up to it
    box(DRESS, pc.x, pc.y, -0.2, 4.6, 1.9, 4.7)
    box(DRESS, pc.x, pc.y, 4.5, 5.0, 2.2, 0.35)
    pe.gable(DRESS, 2.3, 5.0, 4.85, 0.9, -2.0, 0.2)
    for k in (-1, 1):
        pe.box(DRESS, 2.3 + k * 1.9, 0.08, 0.4, 0.6, 0.18, 4.1)
    door(pe, 2.3, 1.2, 1.4, 2.0, o=0.04)
    pe.box(STEP, 2.3, 0.45, 0.4, 2.8, 0.9, 0.5)
    pe.box(STEP, 2.3, 0.25, 0.9, 2.6, 0.5, 0.3)
    # ---- bell turret
    ttop = turret()
    log.append("turret top %.2f (game %.2f)" % (ttop, Y0 + ttop))
    return log


def to_world():
    m = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(m)
            ob.data.update()


def game(u, v):
    g = AXG * u + AYG * v
    return (OX + g.x, OZ + g.y)


if __name__ == "__main__":
    out = []
    try:
        reset()
        kit.mat(GLASS, "#1e2a33")
        out += build()
        to_world()
        # preview from the north-east: the pedimented front and the Railway Street side
        cl = Vector((-1.0, 1.15, 0.0))
        cw = Matrix.Rotation(TURN, 3, "Z") @ Vector((cl.x, cl.y, 0.0))
        cam = (cw.x, cw.y, 0.55)
        out.append(finish("st_john_divine", cam=cam, lens=45))
        foot_uv = [(U1, V0), (PORCH_U + 2.3, V0), (PORCH_U + 2.3, V0 - 1.8), (PORCH_U - 2.3, V0 - 1.8),
                   (PORCH_U - 2.3, V0), (U0, V0), (U0, VC - PW), (PU, VC - PW), (PU, VC + PW), (U0, VC + PW),
                   (U0, V1), (U1, V1)]
        out.append("foot " + ", ".join("%.1f, %.1f" % game(u, v) for u, v in foot_uv))
        out.append("Y0 %.2f cornice %.2f ridge %.2f" % (Y0, Y0 + H, Y0 + H + RISE))
        if EXTRA:
            sc = bpy.context.scene
            co = sc.camera
            ob = bpy.data.objects["st_john_divine"]
            bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
            mid = sum(bb, Vector((0, 0, 0))) / 8
            size = max((a - b).length for a in bb for b in bb)
            for nm, d in (("sw", (1.0, -1.0, 0.45)), ("w", (0.6, -1.2, 0.3)), ("n", (-1.0, 0.3, 0.15))):
                dl = Vector(d)
                dw = Matrix.Rotation(TURN, 3, "Z") @ Vector((dl.x, dl.y, 0.0))
                dv = Vector((dw.x, dw.y, dl.z)).normalized()
                co.location = mid + dv * size * 1.5
                co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(EXTRA, "sj_%s.png" % nm)
                bpy.ops.render.render(write_still=True)
    except Exception:
        out.append("FAILED\n%s" % traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
