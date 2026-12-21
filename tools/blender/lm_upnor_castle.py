# Upnor Castle, Upnor (Elizabethan artillery fort on the Medway, 1559-67, rebuilt 1599-1601), on the mapped
# OpenStreetMap outline of the whole enclosure and the game's own placement (scripts/lm_strood.gd
# _upnor_castle). Look from the owner's Gemini render (docs/gemini/landmarks/upnor_castle.png) and what is
# known of the real fort: the ragstone main block on the river front with two round stair turrets, its
# low hipped tile roof behind a battlemented parapet; the triangular water bastion pointing into the river,
# its gun deck and the timber palisade standing in the water; the north and south towers, square to the
# land and round to the river; the courtyard curtain walls stepping down the slope; and the landward
# gatehouse, ragstone below and red brick above with stone quoins, clock, gun loops, stair turret, white
# bell turret and flagstaff, the brick-walled bridge over the ditch and the leaning palisade on the wall.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_upnor_castle.py
# (log: tools/blender/upnor_castle.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, Blender z = height above Y0.
import bpy, bmesh, math, os, sys, gzip, struct, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, prism, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "upnor_castle.log")
OX, OZ, Y0 = -200.0, -1870.0, -1.4

# mapped footprint (game x, z): the whole fort enclosure
FOOT = [(-185.7, -1891.1), (-212.6, -1900.3), (-221.1, -1875.7), (-229.9, -1850.2), (-208.8, -1843.0),
        (-203.3, -1841.1), (-168.6, -1860.2)]
P0, P1, P2, P3, P4, P5, P6 = FOOT
GATE = (-221.1, -1875.7)
MID = (-200.0, -1870.0)

RAG, BRICK, ASH, TILE, TIMB = "ch_rag", "ch_brick_old", "ch_ashlar_lt", "ch_tile", "ch_timber"
DARK, LEAD, WHITE, GLASS, PAVE = "#2a2724", "#6f7479", "#ecebe6", "glass", "ch_paving"
IRON = "#26282a"

# ---------------------------------------------------------------- terrain (same sampling as Terrain.height)
_T = {}


def terrain(x, z):
    i, j = math.floor(x / 1000.0), math.floor(z / 1000.0)
    if (i, j) not in _T:
        p = os.path.join(kit.ROOT, "data", "terrain", "h_%d_%d.bin" % (i, j))
        raw = gzip.open(p).read()
        _T[(i, j)] = struct.unpack("<%dh" % (len(raw) // 2), raw)
    h = _T[(i, j)]
    n = 201
    fx, fz = (x - i * 1000.0) / 5.0, (z - j * 1000.0) / 5.0
    a, b = min(max(int(math.floor(fx)), 0), n - 2), min(max(int(math.floor(fz)), 0), n - 2)
    tx, tz = min(max(fx - a, 0.0), 1.0), min(max(fz - b, 0.0), 1.0)
    k = b * n + a
    l0 = h[k] * 0.1 * (1 - tx) + h[k + 1] * 0.1 * tx
    l1 = h[k + n] * 0.1 * (1 - tx) + h[k + n + 1] * 0.1 * tx
    return l0 * (1 - tz) + l1 * tz


# ---------------------------------------------------------------- local frames (as LmStrood._kit / _face)
class Fr:
    """Game-plan frame: point = c + u * ax + v * ay, ay = (-ax.z, ax.x); heights above Y0."""

    def __init__(self, c, ax):
        L = math.hypot(ax[0], ax[1])
        self.c = c
        self.ax = (ax[0] / L, ax[1] / L)
        self.ay = (-self.ax[1], self.ax[0])
        self.rot = math.atan2(-self.ax[1], self.ax[0])

    def g(self, u, v):
        return (self.c[0] + u * self.ax[0] + v * self.ay[0], self.c[1] + u * self.ax[1] + v * self.ay[1])

    def p(self, u, v):
        x, z = self.g(u, v)
        return (x - OX, -(z - OZ))

    def pt(self, u, v, h):
        x, y = self.p(u, v)
        return (x, y, h)

    def box(self, key, u0, u1, v0, v1, z0, z1):
        u0, u1 = min(u0, u1), max(u0, u1)
        v0, v1 = min(v0, v1), max(v0, v1)
        x, y = self.p((u0 + u1) * 0.5, (v0 + v1) * 0.5)
        return box(key, x, y, z0, u1 - u0, v1 - v0, z1 - z0, self.rot)

    def cyl(self, key, u, v, z0, h, r, verts=12, r_top=None):
        x, y = self.p(u, v)
        return cyl(key, x, y, z0, h, r, verts, r_top)

    def disc(self, key, u, vf, s, z, r, depth, verts=8):
        """Round plate on a wall face at v = vf, standing `depth` out (s = outward sign of v)."""
        return beam(key, self.pt(u, vf, z), self.pt(u, vf + s * depth, z), r, verts=verts)


def face(a, b, inside):
    """Frame on the wall a-b: u along the wall from its middle, +v pointing away from `inside`."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dz)
    d = (dx / L, dz / L)
    s = 1.0
    if (-d[1]) * (inside[0] - a[0]) + d[0] * (inside[1] - a[1]) > 0:
        d = (-d[0], -d[1])
        s = -1.0
    return Fr(((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5), d), L, s


def hull(key, pts):
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in pts]
    bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("hull", bm, key)


def merlons(F, u0, u1, v0, v1, z, w=0.85, gap=0.75, h=0.85, key=RAG):
    n = max(1, int((u1 - u0 + gap) / (w + gap)))
    span = n * w + (n - 1) * gap
    s = u0 + (u1 - u0 - span) * 0.5
    for i in range(n):
        a = s + i * (w + gap)
        F.box(key, a, a + w, v0, v1, z, z + h)


def window(F, u, vf, s, z0, w, h, frame=ASH, glass=GLASS, mull=True):
    """Stone-framed window standing just proud of the wall face at v = vf (s = outward sign)."""
    F.box(frame, u - w / 2 - 0.16, u + w / 2 + 0.16, vf, vf + s * 0.06, z0 - 0.16, z0 + h + 0.16)
    F.box(glass, u - w / 2, u + w / 2, vf + s * 0.06, vf + s * 0.09, z0, z0 + h)
    if mull:
        F.box(frame, u - 0.05, u + 0.05, vf + s * 0.06, vf + s * 0.12, z0, z0 + h)


def loop(F, u, vf, s, z0, w=0.35, h=0.9):
    """Narrow gun loop: dark slot in a stone surround."""
    F.box(ASH, u - w / 2 - 0.12, u + w / 2 + 0.12, vf, vf + s * 0.05, z0 - 0.12, z0 + h + 0.12)
    F.box(DARK, u - w / 2, u + w / 2, vf + s * 0.05, vf + s * 0.08, z0, z0 + h)


def door(F, u, vf, s, z0, w, h, key=TIMB, arch_key=ASH):
    """Plank door under a round stone arch, proud of the face."""
    F.box(arch_key, u - w / 2 - 0.25, u - w / 2, vf, vf + s * 0.1, z0, z0 + h)
    F.box(arch_key, u + w / 2, u + w / 2 + 0.25, vf, vf + s * 0.1, z0, z0 + h)
    F.box(key, u - w / 2, u + w / 2, vf, vf + s * 0.07, z0, z0 + h)
    r = w / 2 + 0.12
    segs = 4
    prev = None
    for i in range(segs + 1):
        a = math.pi * i / segs
        q = F.pt(u + math.cos(a) * r, vf + s * 0.05, z0 + h + math.sin(a) * r)
        if prev:
            beam(arch_key, prev, q, 0.1, 0.25)
        prev = q
    F.box(DARK, u - w / 2, u + w / 2, vf, vf + s * 0.04, z0 + h, z0 + h + w / 2 - 0.05)


# ---------------------------------------------------------------- the fort
def build():
    tg = terrain(*GATE)
    YARD = max(tg, Y0 + 3.0) - Y0
    log = ["terrain at gate %.2f -> YARD %.2f rel" % (tg, YARD)]
    TOP = YARD + 4.0

    # ---- landward curtain wall and gatehouse (u southwards along the wall, +v landward = outside)
    G = Fr(GATE, (-0.3264, 0.9452))
    for (a, b) in ((-26.5, -3.5), (3.5, 26.5)):
        G.box(RAG, a, b, -1.1, 0.0, YARD - 1.5, TOP)
        G.box(BRICK, a, b, -1.2, 0.1, TOP, TOP + 0.3)
        # palisade of stakes leaning out over the ditch, on a rail
        n = int((b - a) / 1.5)
        for i in range(n):
            u = a + (i + 0.5) * (b - a) / n
            beam(TIMB, G.pt(u, 0.05, TOP + 0.2), G.pt(u, 1.35, TOP + 1.9), 0.13, 0.13)
        beam(TIMB, G.pt(a + 0.3, 0.55, TOP + 0.85), G.pt(b - 0.3, 0.55, TOP + 0.85), 0.1, 0.16)
    log.append("curtain top %.2f" % TOP)

    GM, GH = YARD + 6.5, YARD + 13.0
    G.box(RAG, -3.5, 3.5, -5.5, 1.2, YARD - 1.5, GM)
    G.box(BRICK, -3.5, 3.5, -5.5, 1.2, GM, GH)
    G.box(ASH, -3.6, 3.6, -5.6, 1.3, GM - 0.2, GM + 0.05)
    # brick parapet with stone coping and small battlements
    G.box(BRICK, -3.55, 3.55, -5.55, 1.25, GH, GH + 0.6)
    G.box(ASH, -3.65, 3.65, -5.65, 1.35, GH + 0.6, GH + 0.75)
    merlons(G, -3.2, 3.2, 0.75, 1.25, GH + 0.75, 0.9, 0.8, 0.7, BRICK)
    merlons(G, -3.2, 3.2, -5.55, -5.05, GH + 0.75, 0.9, 0.8, 0.7, BRICK)
    for ux in (-3.5, 3.5):
        o = 1 if ux > 0 else -1
        # quoins on the brick storey: alternating long and short stones at all four corners
        for k in range(5):
            z = GM + 0.2 + k * 1.25
            for vf in (1.2, -5.5):
                sv = 1 if vf > 0 else -1
                ln, lw = (0.8, 0.45) if k % 2 == 0 else (0.45, 0.8)
                G.box(ASH, ux - o * ln, ux + o * 0.05, vf - sv * lw, vf + sv * 0.05, z, z + 0.5)
    # buttress piers either side of the gate arch, the arch and its doors
    for u in (-2.6, 2.6):
        G.box(RAG, u - 0.65, u + 0.65, 1.2, 2.4, YARD - 1.5, YARD + 5.0)
        G.box(ASH, u - 0.72, u + 0.72, 1.15, 2.47, YARD + 5.0, YARD + 5.25)
    door(G, 0.0, 1.2, 1, YARD - 0.2, 2.3, 2.7, DARK)
    G.box(TIMB, -1.1, 1.1, 1.2, 1.32, YARD - 0.2, YARD + 2.4)
    G.box(IRON, -0.04, 0.04, 1.32, 1.36, YARD - 0.2, YARD + 2.4)
    # coat of arms panel over the arch, clock above it
    G.box(ASH, -0.7, 0.7, 1.2, 1.3, YARD + 5.5, YARD + 6.5)
    G.disc(ASH, 0.0, 1.2, 1, YARD + 9.4, 0.9, 0.1, 12)
    G.disc(WHITE, 0.0, 1.2, 1, YARD + 9.4, 0.72, 0.14, 12)
    beam(IRON, G.pt(0.0, 1.36, YARD + 9.4), G.pt(0.0, 1.36, YARD + 9.95), 0.04, 0.06)
    beam(IRON, G.pt(0.0, 1.36, YARD + 9.4), G.pt(0.38, 1.36, YARD + 9.25), 0.04, 0.06)
    # gun loops and windows on the brick storey, all four faces
    for u in (-1.8, 1.8):
        loop(G, u, 1.2, 1, GH - 2.2, 0.5, 0.8)
        window(G, u, -5.5, -1, GH - 2.4, 0.9, 1.1)
        window(G, u, -5.5, -1, YARD + 1.0, 0.8, 1.2)
    window(G, 0.0, 1.2, 1, YARD + 7.1, 0.7, 1.0)
    door(G, -1.4, -5.5, -1, YARD - 0.2, 1.3, 2.2)
    Fs = Fr(G.g(0, -2.15), (G.ay[0], G.ay[1]))  # side faces: u along the old v, +v towards old -u
    for side in (-1, 1):
        # side wall faces at old u = +-3.5 -> in Fs the face is v = -side*3.5 (outward -side)
        vf = -side * 3.5
        loop(Fs, 0.0, vf, -side, GH - 2.2, 0.45, 0.75)
    # stair turret at the rear (courtyard) corner, rising above the parapet
    G.box(RAG, 2.2, 4.6, -7.2, -4.8, YARD - 1.5, GM)
    G.box(BRICK, 2.2, 4.6, -7.2, -4.8, GM, GH + 1.9)
    G.box(ASH, 2.1, 4.7, -7.3, -4.7, GH + 1.9, GH + 2.1)
    G.box(LEAD, 2.3, 4.5, -7.1, -4.9, GH + 2.1, GH + 2.2)
    for z in (YARD + 2.0, YARD + 5.0, YARD + 8.5):
        loop(G, 3.4, -7.2, -1, z, 0.3, 0.7)
    # white timber bell turret with a lead cap, bell, ball finial and flagstaff
    bu, bv = 0.0, -2.2
    G.box(WHITE, bu - 0.85, bu + 0.85, bv - 0.85, bv + 0.85, GH, GH + 0.9)
    for cu in (-0.75, 0.75):
        for cv in (-0.75, 0.75):
            G.box(WHITE, bu + cu - 0.1, bu + cu + 0.1, bv + cv - 0.1, bv + cv + 0.1, GH + 0.9, GH + 2.2)
    G.cyl("#5a4a2a", bu, bv, GH + 1.1, 0.8, 0.38, 8, 0.2)
    G.box(WHITE, bu - 0.95, bu + 0.95, bv - 0.95, bv + 0.95, GH + 2.2, GH + 2.4)
    cap = [G.pt(bu + a, bv + b, GH + 2.4) for a in (-0.95, 0.95) for b in (-0.95, 0.95)]
    hull(LEAD, cap + [G.pt(bu, bv, GH + 3.6)])
    G.cyl("#b8963a", bu, bv, GH + 3.55, 0.3, 0.15, 8)
    G.cyl(WHITE, bu, bv, GH + 3.8, 3.6, 0.05, 6, 0.035)
    G.box("#c8102e", bu + 0.05, bu + 1.35, bv - 0.02, bv + 0.02, GH + 6.7, GH + 7.3)
    BELL_TOP = GH + 3.85
    # brick-walled bridge across the ditch to the gate; the ditch is not in the 5 m terrain and the ground
    # rises away from the gate, so the deck ramps up to stay on top of the LIDAR ground
    vs = (1.2, 6.1, 11.0)
    dk = [max(YARD - 0.2, max(terrain(*G.g(uu, v)) for uu in (-2.1, 0.0, 2.1)) - Y0 + 0.08) for v in vs]
    for i in range(1, len(dk)):
        dk[i] = max(dk[i], dk[i - 1])
    log.append("bridge deck %s rel" % ", ".join("%.2f" % d for d in dk))

    def ramp(key, u0, u1, i, za, zb, va=None):
        """Sloped slab from v = vs[i] (or va) to vs[i + 1]; za / zb are (bottom, top) at each end."""
        a, b = (va if va is not None else vs[i]), vs[i + 1]
        pts = [G.pt(u, a, z) for u in (u0, u1) for z in za]
        pts += [G.pt(u, b, z) for u in (u0, u1) for z in zb]
        hull(key, pts)

    for i in range(len(vs) - 1):
        a, b = dk[i], dk[i + 1]
        va = 2.4 if i == 0 else None
        for u in (-2.1, 2.1):
            ramp(BRICK, u - 0.2, u + 0.2, i, (YARD - 1.4, a + 1.1), (YARD - 1.4, b + 1.1), va)
            ramp(ASH, u - 0.26, u + 0.26, i, (a + 1.1, a + 1.22), (b + 1.1, b + 1.22), va)
        ramp(PAVE, -1.9, 1.9, i, (YARD - 0.5, a), (YARD - 0.5, b))

    # ---- courtyard side walls, stepping down the slope to the towers (+v outside)
    for (a, b) in ((P1, P0), (P3, P4), (P4, P5)):
        F, L, s = face(a, b, MID)
        n = max(1, int(round(L / 4.5)))
        for i in range(n):
            u0, u1 = -L / 2 + i * L / n, -L / 2 + (i + 1) * L / n
            hs = [terrain(*F.g(uu, -0.5)) - Y0 for uu in (u0, (u0 + u1) / 2, u1)]
            top = min(TOP, max(hs) + 4.0)
            F.box(RAG, u0 - 0.02, u1 + 0.02, -1.1, 0.0, -0.5, top)
            F.box(BRICK, u0 - 0.02, u1 + 0.02, -1.2, 0.1, top, top + 0.3)

    # ---- main block on the river front (u along the river southwards, +v landward)
    M = Fr((-201.6, -1868.85), (-0.382, 0.924))
    MH = YARD + 7.5
    COURT = terrain(*M.g(0.0, 7.0)) - Y0
    DECK = max(4.6, min(7.5, max(terrain(*M.g(uu, -7.0)) for uu in (-9.0, 0.0, 9.0)) - Y0 + 0.3))
    log.append("main block parapet %.2f, court %.2f, deck %.2f rel" % (MH, COURT, DECK))
    M.box(RAG, -13.0, 13.0, -5.5, 5.5, -0.5, MH)
    M.box(ASH, -13.12, 13.12, -5.62, 5.62, YARD - 0.4, YARD - 0.15)        # string course
    M.box(RAG, -13.0, 13.0, -5.5, -4.9, MH, MH + 0.6)                     # parapet
    M.box(RAG, -13.0, 13.0, 4.9, 5.5, MH, MH + 0.6)
    M.box(RAG, -13.0, -12.4, -4.9, 4.9, MH, MH + 0.6)
    M.box(RAG, 12.4, 13.0, -4.9, 4.9, MH, MH + 0.6)
    merlons(M, -9.0, 9.0, -5.5, -4.95, MH + 0.6)
    merlons(M, -12.9, 12.9, 4.95, 5.5, MH + 0.6)
    Fe = [Fr(M.g(e * 12.7, 0.0), (M.ay[0], M.ay[1])) for e in (-1, 1)]
    for Fx in Fe:
        merlons(Fx, -4.4, 4.4, -0.3, 0.3, MH + 0.6)
    # low hipped clay-tile roof behind the parapet, two brick chimney stacks
    rb = [M.pt(a, b, MH + 0.1) for a in (-12.3, 12.3) for b in (-4.8, 4.8)]
    hull(TILE, rb + [M.pt(-7.8, 0.0, MH + 3.4), M.pt(7.8, 0.0, MH + 3.4)])
    for u in (-5.0, 5.0):
        M.box(BRICK, u - 0.6, u + 0.6, 1.2, 2.4, MH + 1.0, MH + 4.6)
        M.box(ASH, u - 0.7, u + 0.7, 1.1, 2.5, MH + 4.6, MH + 4.8)
    # round stair turrets on the river face, battlemented
    for su in (-11.0, 11.0):
        M.cyl(RAG, su, -5.5, -0.5, MH + 2.6, 2.0, 12)
        M.cyl(ASH, su, -5.5, MH + 2.3, 0.3, 2.12, 12)
        M.cyl(LEAD, su, -5.5, MH + 2.6, 0.06, 1.7, 12)
        for i in range(7):
            a = math.pi * 2 * (i + 0.5) / 7
            cu, cv = su + math.cos(a) * 1.68, -5.5 + math.sin(a) * 1.68
            x, y = M.p(cu, cv)
            box(RAG, x, y, MH + 2.6, 0.75, 0.6, 0.85, M.rot - a + math.pi / 2)
        for z in (YARD + 1.0, YARD + 4.5):
            # loops on the river side of the drum (v = -7.5 front)
            loop(M, su, -7.52, -1, z, 0.3, 0.8)
    # river face: gun ports at deck level, two rows of stone-mullioned windows, doors onto the bastion
    for u in (-7.0, -3.5, 0.0, 3.5, 7.0):
        M.disc(DARK, u, -5.5, -1, DECK + 3.3, 0.42, 0.07, 8)
        M.disc(ASH, u, -5.5, -1, DECK + 3.3, 0.6, 0.04, 8)
        window(M, u, -5.5, -1, YARD + 1.0, 1.0, 1.5)
        window(M, u, -5.5, -1, YARD + 4.3, 1.0, 1.6)
    for u in (-5.25, 0.0, 5.25):
        door(M, u, -5.5, -1, DECK, 1.3, 2.2)
    # courtyard face: windows over two storeys, doors at yard level
    for u in (-9.0, -4.5, 0.0, 4.5, 9.0):
        window(M, u, 5.5, 1, YARD + 1.0, 1.0, 1.5)
        window(M, u, 5.5, 1, YARD + 4.3, 1.0, 1.6)
    for u in (-6.75, 6.75):
        door(M, u, 5.5, 1, COURT, 1.2, 2.2)
    # end walls: a window each storey
    for i, Fx in enumerate(Fe):
        vf = -0.3 if i else 0.3
        sgn = -1 if i else 1
        # Fe frames are centred 12.7 along u; the end face is 0.3 further out
        window(Fx, 0.0, vf, sgn, YARD + 4.3, 0.9, 1.4)

    # ---- north and south towers: square to the land, round to the river, battlemented
    TT = YARD + 8.0
    for c in ((-187.5, -1889.5), (-205.5, -1844.0)):
        T = Fr(c, M.ax)
        T.box(RAG, -3.0, 3.0, -3.5, 3.5, -0.5, TT)
        T.cyl(RAG, 0.0, -3.5, -0.5, TT + 0.0, 3.0, 16)
        T.box(ASH, -3.12, 3.12, -3.5, 3.62, TT - 0.35, TT)
        T.cyl(ASH, 0.0, -3.5, TT - 0.35, 0.35, 3.12, 16)
        T.box(ASH, -3.12, 3.12, -3.5, 3.62, YARD - 0.4, YARD - 0.15)
        T.cyl(ASH, 0.0, -3.5, YARD - 0.4, 0.25, 3.12, 16)
        T.box(LEAD, -2.6, 2.6, -3.5, 3.0, TT, TT + 0.06)
        T.cyl(LEAD, 0.0, -3.5, TT, 0.06, 2.6, 16)
        merlons(T, -2.7, 2.7, 2.95, 3.5, TT, 0.8, 0.7)
        Ts = [Fr(T.g(e * 2.75, 0.0), (T.ay[0], T.ay[1])) for e in (-1, 1)]
        for Fx in Ts:
            merlons(Fx, -3.3, 3.3, -0.25, 0.25, TT, 0.8, 0.7)
        for i in range(7):
            a = math.pi + math.pi * (i + 0.5) / 7
            x, y = T.p(math.cos(a) * 2.7, -3.5 + math.sin(a) * 2.7)
            box(RAG, x, y, TT, 0.75, 0.55, 0.85, T.rot - a + math.pi / 2)
        tg_ = terrain(*c) - Y0
        for z in (YARD + 1.2, TT - 3.0):
            window(T, 0.0, -6.56, -1, z, 0.6, 1.1, mull=False)
        for z in (YARD + 1.2, TT - 3.0):
            window(T, 0.0, 3.5, 1, z, 0.8, 1.2)
        door(T, 1.2, 3.5, 1, max(YARD - 1.0, tg_), 1.1, 2.1)

    # ---- water bastion: angled walls to the point in the river, gun deck, palisade in the water
    walls = []
    for a in (P0, P5):
        F, L, s = face(a, P6, (-190.0, -1865.0))
        walls.append((F, L, s))
        F.box(RAG, -L / 2 - 0.6, L / 2 + 0.6, -1.2, 0.0, -1.5, DECK + 1.0)
        F.box(ASH, -L / 2 - 0.6, L / 2 + 0.6, -1.3, 0.1, DECK + 1.0, DECK + 1.2)
        merlons(F, -L / 2 + 1.2, L / 2 - 1.2, -0.75, 0.05, DECK + 1.2, 1.6, 1.4, 0.9)
        # plinth batter at the foot
        F.box(RAG, -L / 2 - 0.6, L / 2 + 0.6, -1.2, 0.5, -1.5, 0.6)
        for i in range(2):
            loop(F, -L / 2 + L * (i + 1) / 3, 0.0, 1, DECK - 2.2, 0.4, 0.6)
    # gun deck over the triangle, its low retaining edge on the land side
    tri = [Vector((x - OX, -(z - OZ))) for (x, z) in (P0, P6, P5)]
    cen = (tri[0] + tri[1] + tri[2]) / 3
    def inset(a, b, d):
        e = (b - a).normalized()
        n = Vector((-e.y, e.x))
        if n.dot(cen - a) < 0:
            n = -n
        return a + n * d, e

    def cross(p, e, q, f):
        den = e.x * f.y - e.y * f.x
        t = ((q.x - p.x) * f.y - (q.y - p.y) * f.x) / den
        return p + e * t

    pa, ea = inset(tri[0], tri[1], 0.7)
    pb, eb = inset(tri[2], tri[1], 0.7)
    deck = [pa, cross(pa, ea, pb, eb), pb, Vector(M.p(12.9, -5.45)), Vector(M.p(-12.9, -5.45))]
    deck = [tuple(p) for p in deck]
    prism(RAG, deck, -0.5, DECK - 0.3)
    prism(PAVE, deck, DECK - 0.3, DECK)
    # cannon on wooden carriages pointing out through the embrasures
    for (F, L, s) in walls:
        for fr in (0.3, 0.65):
            u = -L / 2 + L * fr
            F.box(TIMB, u - 0.5, u + 0.5, -3.6, -2.0, DECK, DECK + 0.55)
            beam(IRON, F.pt(u, -3.9, DECK + 0.8), F.pt(u, -0.9, DECK + 0.95), 0.2, verts=8)
    # palisade of stakes standing in the river, 6 m out from the bastion walls
    lines = []
    for (F, L, s) in walls:
        lines.append((Vector(F.p(-L / 2 - 3.0, 6.0)), Vector(F.p(L / 2 + 3.0, 6.0))))
    (a0, a1), (b0, b1) = lines
    # meet the two runs at the point where the offset lines cross
    d1, d2 = a1 - a0, b1 - b0
    den = d1.x * d2.y - d1.y * d2.x
    t = ((b0.x - a0.x) * d2.y - (b0.y - a0.y) * d2.x) / den
    X = a0 + d1 * t
    runs = []
    for (p, q) in ((a0, a1), (b0, b1)):
        far = p if (p - X).length > (q - X).length else q
        runs.append((far, X))
    stakes = 0
    for (p, q) in runs:
        d = q - p
        L = d.length
        ang = math.atan2(d.y, d.x)
        n = int(L / 1.25)
        for i in range(n + 1):
            c = p + d * (i / n)
            box(TIMB, c.x, c.y, -2.5, 0.22, 0.2, 2.5 + 4.2 + (0.25 if i % 2 else 0.0), ang)
            stakes += 1
        for z in (1.6, 3.4):
            m = (p + q) * 0.5
            nrm = Vector((-d.y, d.x)).normalized()
            mm = m + nrm * 0.0
            box(TIMB, mm.x, mm.y, z, L, 0.12, 0.22, ang)
    log.append("palisade stakes %d" % stakes)
    log.append("bell turret top %.2f rel (%.2f abs), flagstaff %.2f rel" % (BELL_TOP, BELL_TOP + Y0, GH + 7.4))
    return log, YARD, MH, TT, GH


def terrain_preview():
    """Preview-only ground: the LIDAR terrain around the fort and the river at the game's water level."""
    S, R = 5.0, 70
    nx = int(2 * R / S) + 1
    verts, faces = [], []
    for j in range(nx):
        for i in range(nx):
            x, z = OX - R + i * S, OZ - R + j * S
            verts.append((x - OX, -(z - OZ), terrain(x, z) - Y0))
    for j in range(nx - 1):
        for i in range(nx - 1):
            a = j * nx + i
            faces.append((a, a + nx, a + nx + 1, a + 1))
    g = poly("#6f7c4e", verts, faces)
    g.name = "preview_ground"
    w = box("#4f6672", 0, 0, 1.0 - Y0 - 0.05, 2 * R, 2 * R, 0.05)
    w.name = "preview_water"
    return [g, w]


if __name__ == "__main__":
    out = []
    try:
        reset()
        log, YARD, MH, TT, GH = build()
        out += log
        info = finish("upnor_castle", preview=False)
        out.append(info)
        ob = bpy.data.objects["upnor_castle"]
        extra = terrain_preview()
        for e in extra:
            e.select_set(False)
        kit.render_preview(ob, "upnor_castle", (1.0, -0.55, 0.6), 40, 0.8)
        alt = os.environ.get("UPNOR_ALT")
        if alt:
            sc = bpy.context.scene
            co = sc.camera
            bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
            mid = sum(bb, Vector((0, 0, 0))) / 8
            co.location = Vector((2 * mid.x - co.location.x, 2 * mid.y - co.location.y, co.location.z))
            co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = alt
            bpy.ops.render.render(write_still=True)
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
