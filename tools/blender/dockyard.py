# Chatham Historic Dockyard and Fort Amherst pack: covered slip, Ropery sections, guard house, bastion with
# sally port, slipway apron, and maritime props (capstan, bollard, anchor, cannon on carriage, portal crane).
# Placements for every model are listed in docs/ASSETS_DOCKYARD.md.
#
# Run (headless, the launcher detaches so poll the log):
#   blender-launcher.exe --background --python tools/blender/dockyard.py [-- covered_slip anchor ...]
# Log: tools/blender/dockyard.log (ends "DONE"). Models: assets/models/<name>.glb; previews:
# tools/blender/previews/<name>.png.
#
# Axes as kit.py: Blender x = game x, Blender -y = game z, z = height. covered_slip is built in map
# orientation round its origin (no rotation in game). The other models face Blender -y (game +z) or run along
# Blender +x and are turned in game (yaw values in the doc).
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, cyl, arch, window, gable_roof, gable_end, hip_roof, finish, reset

LOG = os.path.join(kit.HERE, "dockyard.log")
NOTES = []

GLASS = "#1b2228"      # mapped to the game's "glass"
FRAME = "#e9e9e4"
STONE = "ch_greystone"
PALE = "#d8d2c4"       # stone sills, cornices
BRICK = "ch_brick_old"
BRICK_RED = "ch_brick_red"
TIMBER = "#6b5440"     # bare structural timber
IRON = "#26292c"
BLACK = "#101112"


# ---------------------------------------------------------------- local helpers (kit.py is shared: not edited)

def mesh(key, verts, faces, recalc=False):
    """Mesh from verts and faces; repeated indices in a face are dropped (quads that close to a point become
    triangles). recalc=True points the normals outward (closed solids only)."""
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        idx = []
        for i in f:
            if i not in idx:
                idx.append(i)
        if len(idx) < 3:
            continue
        try:
            bm.faces.new([vs[i] for i in idx])
        except ValueError:
            pass
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    return kit._obj("mesh", bm, key)


def slab(key, grid, t=0.3):
    """A sheet `t` thick hanging under a grid of surface points grid[i][j] (rows by columns); coincident
    points are welded, so a row closing to an apex makes a cone."""
    verts, look = [], {}

    def vid(p):
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        if k not in look:
            look[k] = len(verts)
            verts.append(k)
        return look[k]

    n, m = len(grid), len(grid[0])
    T = [[vid(p) for p in row] for row in grid]
    B = [[vid((p[0], p[1], p[2] - t)) for p in row] for row in grid]
    f = []
    for i in range(n - 1):
        for j in range(m - 1):
            f.append((T[i][j], T[i + 1][j], T[i + 1][j + 1], T[i][j + 1]))
            f.append((B[i][j + 1], B[i + 1][j + 1], B[i + 1][j], B[i][j]))
    for i in range(n - 1):
        for j in (0, m - 1):
            f.append((T[i][j], B[i][j], B[i + 1][j], T[i + 1][j]))
    for j in range(m - 1):
        for i in (0, n - 1):
            f.append((T[i][j], T[i][j + 1], B[i][j + 1], B[i][j]))
    return mesh(key, verts, f, recalc=True)


def oface(key, pts, out):
    """One flat face through pts, wound so its normal points along `out`."""
    p = [Vector(q) for q in pts]
    nrm = Vector((0, 0, 0))
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]
        nrm += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    if nrm.dot(Vector(out)) < 0:
        p.reverse()
    return mesh(key, [tuple(q) for q in p], [tuple(range(len(p)))])


def fq(key, axis, plane, c, z0, w, h, face):
    """Flat upright rectangle on the plane y=plane (axis "y", c = x centre) or x=plane (axis "x", c = y
    centre), facing -1/+1 along that axis."""
    if axis == "y":
        pts = [(c - w / 2, plane, z0), (c + w / 2, plane, z0), (c + w / 2, plane, z0 + h), (c - w / 2, plane, z0 + h)]
        out = (0, face, 0)
    else:
        pts = [(plane, c - w / 2, z0), (plane, c + w / 2, z0), (plane, c + w / 2, z0 + h), (plane, c - w / 2, z0 + h)]
        out = (face, 0, 0)
    return oface(key, pts, out)


def abox(key, axis, plane, c, z0, w, d, h, face):
    """A box standing proud of a wall: w along the wall, d out from it (towards `face`), h high."""
    if axis == "y":
        return box(key, c, plane + face * d / 2, z0, w, d, h)
    return box(key, plane + face * d / 2, c, z0, d, w, h)


def lean_win(axis, plane, c, z0, w, h, face, head=None, bars=True, sill=PALE):
    """A cheap window for long facades: glass, a glazing cross, a stone sill and an optional brick head."""
    fq(GLASS, axis, plane + face * 0.015, c, z0, w, h, face)
    if bars:
        fq(FRAME, axis, plane + face * 0.03, c, z0, 0.07, h, face)
        fq(FRAME, axis, plane + face * 0.03, c, z0 + h * 0.55, w, 0.07, face)
    if sill:
        abox(sill, axis, plane, c, z0 - 0.12, w + 0.22, 0.14, 0.12, face)
    if head:
        abox(head, axis, plane, c, z0 + h, w + 0.3, 0.06, 0.3, face)


def tube(key, a, b, r0, r1, verts=12):
    """Tapered round bar from a (radius r0) to b (radius r1)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    z = d / L
    x = z.cross(Vector((0, 0, 1)))
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    y = z.cross(x)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r0, radius2=r1, depth=L)
    for v in bm.verts:
        c = v.co.copy()
        v.co = a + x * c.x + y * c.y + z * (c.z + L / 2)
    return kit._obj("tube", bm, key)


def snap():
    return {o.as_pointer() for o in bpy.context.scene.objects}


def move_new(since, M):
    """Apply matrix M to the mesh data of every object made since snapshot `since`."""
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and o.as_pointer() not in since:
            o.data.transform(M)
            o.data.update()


def note(s):
    NOTES.append(s)


# ---------------------------------------------------------------- No. 3 Covered Slip (1838)

# Mapped footprint "No. 3 Covered Slipway" (tile -1_-1): river end mid (-231.3, -738.3), long side direction
# (51.6, 34.4) in game x/z, half width 21.1 m. Origin (game) = river end mid + 32.5 m along the axis.
SLIP_O = (-204.3, -720.2)
SLIP_G = 4.5      # LIDAR ground inland of the river end (the footprint's _g, 1.3, is the river-end level)
POST_FOOT = -3.5  # posts and slip bed reach down to the river-end ground
SLIP_HALF = [(0.0, 19.8), (6.5, 18.3), (12.5, 15.0), (17.0, 10.6), (21.3, 4.0)]


def _slip_z(r):
    r = abs(r)
    for (r0, z0), (r1, z1) in zip(SLIP_HALF, SLIP_HALF[1:]):
        if r <= r1:
            return z0 + (z1 - z0) * (r - r0) / (r1 - r0)
    return SLIP_HALF[-1][1]


def covered_slip():
    """Timber-framed slip roof: a curved (four-pitch) roof with rooflights on open timber frames, a rounded
    landward end and a boarded screen high over the river end. ~92 m long, 42.6 m wide, 19.8 m to the ridge."""
    ru, au = -32.5, 38.0          # river end and start of the apse, along local +x (towards land)
    prof = [(-r, z) for r, z in reversed(SLIP_HALF)] + [(r, z) for r, z in SLIP_HALF[1:]]
    ROOF, BOARD = "ch_sheet_lt", "#e8e5dc"
    # main roof and apse
    slab(ROOF, [[(x, y, z) for y, z in prof] for x in (ru - 0.6, au)], 0.3)
    apse = []
    for i in range(9):
        a = math.radians(-90 + 22.5 * i)
        apse.append([(au + r * math.cos(a), r * math.sin(a), z) for r, z in reversed(SLIP_HALF)])
    slab(ROOF, apse, 0.3)
    box("#aeb3b6", (ru - 0.6 + au) / 2, 0, 19.65, au - ru + 0.6, 0.9, 0.35)
    # rooflights in the two middle pitches each side, one pair per bay
    nb = 10
    bay = (au - ru) / nb
    for k in range(nb):
        xc = ru + (k + 0.5) * bay
        for s in (-1, 1):
            for r0, r1 in ((6.5, 12.5), (12.5, 17.0)):
                ya, yb = s * (r0 + (r1 - r0) * 0.22), s * (r0 + (r1 - r0) * 0.78)
                g = [[(x, y, _slip_z(y) + 0.07) for y in (ya, yb)] for x in (xc - 1.4, xc + 1.4)]
                slab("glass", g, 0.05)
    # frames: aisle posts at the eaves, tall arcade posts, ties, struts, king posts, principal rafters.
    # Posts and the slip bed go down to POST_FOOT: the LIDAR ground falls ~3 m over the first 10 m at the river
    # end (4.5 m inland, 1.5 m at the river end), and the model sits at the inland level.
    for k in range(nb + 1):
        x = ru + k * bay
        for s in (-1, 1):
            box(TIMBER, x, s * 21.0, POST_FOOT, 0.4, 0.4, _slip_z(21.0) - 0.5 - POST_FOOT)
            box(TIMBER, x, s * 12.5, POST_FOOT, 0.55, 0.55, _slip_z(12.5) - 0.45 - POST_FOOT)
            beam(TIMBER, (x, s * 12.5, 4.0), (x, s * 21.0, 4.0), 0.3, 0.35)
            beam(TIMBER, (x, s * 12.5, 8.0), (x, s * 17.0, _slip_z(17.0) - 0.35), 0.25)
            beam(TIMBER, (x, s * 12.5, _slip_z(12.5) - 0.45), (x, s * 0.2, 19.3), 0.3, 0.35)
        beam(TIMBER, (x, -12.5, 14.0), (x, 12.5, 14.0), 0.35, 0.4)
        box(TIMBER, x, 0, 14.2, 0.3, 0.3, 5.2)
    for s in (-1, 1):
        box(TIMBER, (ru + au) / 2, s * 21.0, _slip_z(21.0) - 0.55, au - ru, 0.4, 0.35)
        box(TIMBER, (ru + au) / 2, s * 12.5, _slip_z(12.5) - 0.6, au - ru, 0.5, 0.4)
    # apse posts (outer ring at the eaves, inner ring under the knee)
    for d in (-60, -30, 0, 30, 60):
        a = math.radians(d)
        box(TIMBER, au + 21.0 * math.cos(a), 21.0 * math.sin(a), -1.0, 0.4, 0.4, _slip_z(21.0) + 0.5, a)
    for d in (-45, 0, 45):
        a = math.radians(d)
        box(TIMBER, au + 12.5 * math.cos(a), 12.5 * math.sin(a), -1.0, 0.55, 0.55, _slip_z(12.5) + 0.55, a)
    # boarded screen high across the river end, with a dark gap under the ridge
    top = [(y, z - 0.3) for y, z in prof if z >= 8.0]
    cut = 18.69
    scr = [(-cut, 8.0)] + top + [(cut, 8.0)]
    xs = ru - 0.2
    v = [(xs - 0.12, y, z) for y, z in scr] + [(xs + 0.12, y, z) for y, z in scr]
    n = len(scr)
    f = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    mesh(BOARD, v, f, recalc=True)
    for yy in (-14.0, -7.0, 0.0, 7.0, 14.0):
        box("#cfcac0", xs - 0.15, yy, 8.0, 0.08, 0.25, _slip_z(yy) - 8.4)
    box(BOARD, xs - 0.05, 0, 7.6, 0.3, 2 * cut + 0.6, 0.5)
    # granite slip bed with timber ground ways, ending in a deep granite face at the river end (the
    # slipway_apron tiles carry on below it, at the mapped river-end level)
    box(STONE, (ru + au - 4) / 2, 0, POST_FOOT - 0.1, au - 4 - ru, 16.0, 0.15 - POST_FOOT)
    for s in (-1, 1):
        box("#4a3a2c", (ru + au - 4) / 2, s * 3.2, 0.05, au - 4 - ru, 0.7, 0.22)
    # turn the whole model to the mapped slip (local +x = game direction (0.832, 0.555))
    ang = math.atan2(-34.4, 51.6)
    move_new(set(), Matrix.Rotation(ang, 4, "Z"))
    note("covered_slip: origin game (%.1f, %.1f), ground %.1f, rotation baked (local axis %.2f deg)"
         % (SLIP_O[0], SLIP_O[1], SLIP_G, math.degrees(ang)))
    # preview from the river end, low, so the frames under the roof show
    return finish("covered_slip", cam=(-1.0, -0.35, 0.22), lens=35, zoom=0.75)


# ---------------------------------------------------------------- the Ropery (Double Ropehouse)

RW, RH, RISE = 15.5, 10.8, 3.4
ROWS = ((1.0, 1.7), (4.6, 1.6), (8.1, 1.4))     # window rows: sill height, window height
RBRICK, RHEAD = BRICK, "#8f5640"
RFOOT = -1.6      # walls reach this far below the origin: the ground falls ~1 m over some 60 m sections


def _ropery_band(x0, x1):
    """Long walls, plinth, string courses and eaves cornice between x0 and x1 (both long sides)."""
    hw = RW / 2
    L, xc = x1 - x0, (x0 + x1) / 2
    for s in (-1, 1):
        box(RBRICK, xc, s * (hw - 0.3), RFOOT, L, 0.6, RH - RFOOT)
        box("#5e3328", xc, s * (hw + 0.03), RFOOT, L, 0.12, 0.6 - RFOOT)
        for z in (3.95, 7.45):
            box(RHEAD, xc, s * (hw + 0.03), z, L, 0.1, 0.22)
        box(PALE, xc, s * (hw + 0.08), RH - 0.32, L, 0.22, 0.32)


def ropery_section():
    """60 m of the Ropery: three rows of small windows each side (16 per row), a cart door, slate roof
    (ends open: sections butt end to end, finished by ropery_end)."""
    x0, x1 = -30.0, 30.0
    hw = RW / 2
    _ropery_band(x0, x1)
    gable_roof("ch_slate", x0, x1, -hw, hw, RH, RISE, over=0.35, xover=0.0)
    pitch = (x1 - x0) / 16
    for i in range(16):
        xc = x0 + pitch * (i + 0.5)
        for s in (-1, 1):
            for r, (z0, h) in enumerate(ROWS):
                if s < 0 and r == 0 and i == 8:
                    continue
                lean_win("y", s * hw, xc, z0, 1.05, h, s, head=RHEAD)
    # cart door (front, -y)
    xd = x0 + pitch * 8.5
    fq("#3b2f26", "y", -hw - 0.02, xd, 0.0, 2.6, 3.3, -1)
    for dx in (-0.65, 0.0, 0.65):
        fq("#2b231d", "y", -hw - 0.035, xd + dx, 0.0, 0.06, 3.3, -1)
    abox(PALE, "y", -hw, xd, 3.3, 3.2, 0.12, 0.4, -1)
    for e in (-1, 1):
        abox(PALE, "y", -hw, xd + e * 1.45, 0.0, 0.3, 0.1, 3.3, -1)
    # louvred vents on the ridge
    for xv in (-20.0, 0.0, 20.0):
        box("#4d5257", xv, 0, RH + RISE - 0.35, 1.4, 1.4, 0.9)
        box("#3c4045", xv, 0, RH + RISE + 0.55, 1.7, 1.7, 0.12)
    return finish("ropery_section", cam=(0.35, -1.0, 0.35), lens=50, zoom=0.75)


def ropery_end():
    """6 m end piece: the last bay of side walls and the gable end wall (door, windows, quoins), roof
    overhanging the gable. Runs from x=0 (joins a section) to x=6 (outer gable)."""
    hw = RW / 2
    _ropery_band(0.0, 6.0)
    box(RBRICK, 5.7, 0, RFOOT, 0.6, RW, RH - RFOOT)
    gable_end(RBRICK, 5.7, -hw, hw, RH - 0.05, RISE, t=0.6)
    gable_roof("ch_slate", 0.4, 6.0, -hw, hw, RH, RISE, over=0.35, xover=0.4)
    # plinth, string courses and cornice across the end
    box("#5e3328", 6.03, 0, RFOOT, 0.12, RW + 0.06, 0.6 - RFOOT)
    for z in (3.95, 7.45):
        box(RHEAD, 6.03, 0, z, 0.1, RW + 0.06, 0.22)
    box(PALE, 6.08, 0, RH - 0.32, 0.22, RW + 0.16, 0.32)
    # quoins
    for s in (-1, 1):
        for q in range(9):
            z = -0.1 + q * 1.2
            w = 0.6 if q % 2 == 0 else 0.4
            box(PALE, 6.0 - w / 2 + 0.02, s * (hw + 0.02) - s * 0.0, z, w, 0.06, 0.55)
            box(PALE, 6.02, s * (hw - w / 2 + 0.02), z, 0.06, w, 0.55)
    # side windows (one column each side)
    for s in (-1, 1):
        for z0, h in ROWS:
            lean_win("y", s * hw, 3.0, z0, 1.05, h, s, head=RHEAD)
    # gable end: four columns of windows, a central door, a lunette window in the gable
    for yc in (-5.4, -2.7, 2.7, 5.4):
        for z0, h in ROWS:
            lean_win("x", 6.0, yc, z0, 1.05, h, 1, head=RHEAD)
    for z0, h in ROWS[1:]:
        lean_win("x", 6.0, 0.0, z0, 1.05, h, 1, head=RHEAD)
    fq("#3b2f26", "x", 6.02, 0.0, 0.0, 2.2, 3.0, 1)
    fq("#2b231d", "x", 6.035, 0.0, 0.0, 0.06, 3.0, 1)
    abox(PALE, "x", 6.0, 0.0, 3.0, 2.8, 0.12, 0.4, 1)
    lean_win("x", 6.0, 0.0, RH + 0.6, 1.6, 1.1, 1, head=None, sill=PALE)
    return finish("ropery_end", cam=(1.0, -0.8, 0.45), lens=50, zoom=0.9)


# ---------------------------------------------------------------- dockyard guard house

def dockyard_guard_house():
    """Georgian single-storey guard house, 8.4 x 7.2 m: brick block, hipped slate roof carried forward over
    a Tuscan colonnade, sash windows, panelled door, chimney. Front faces -y (game +z)."""
    W, yb0, yb1 = 8.4, -1.4, 3.6
    H = 4.0
    box(STONE, 0, (yb0 + yb1) / 2, -0.4, W + 0.2, yb1 - yb0 + 0.2, 0.75)
    box(BRICK, 0, (yb0 + yb1) / 2, -0.4, W, yb1 - yb0, H + 0.4)
    box(PALE, 0, (yb0 + yb1) / 2, H - 0.3, W + 0.2, yb1 - yb0 + 0.2, 0.3)
    # porch floor, steps, columns and entablature
    box(STONE, 0, -2.5, -0.4, W + 0.4, 2.3, 0.6)
    box(STONE, 0, -3.85, -0.4, 2.6, 0.5, 0.4)
    for x in (-3.95, -1.3, 1.3, 3.95):
        box(PALE, x, -3.25, 0.2, 0.55, 0.55, 0.22)
        cyl("#ecebe4", x, -3.25, 0.42, 3.0, 0.2, 10, 0.17)
        box(PALE, x, -3.25, 3.42, 0.5, 0.5, 0.2)
    # entablature kept under the hipped roof's eaves (it showed through the roof when 0.5 m deep)
    box("#ecebe4", 0, -3.25, 3.62, W + 0.1, 0.5, 0.38)
    for s in (-1, 1):
        box("#ecebe4", s * (W / 2 - 0.1), -2.3, 3.62, 0.3, 2.3, 0.38)
    hip_roof("ch_slate", -W / 2 - 0.1, W / 2 + 0.1, -3.55, yb1, H + 0.12, 2.3, over=0.35)
    # front: door with fanlight between two sashes
    fq("#2f4a3a", "y", yb0 - 0.02, 0.0, 0.0, 1.1, 2.3, -1)
    fq(GLASS, "y", yb0 - 0.02, 0.0, 2.36, 1.1, 0.5, -1)
    abox("#ecebe4", "y", yb0, 0.0, 2.3, 1.5, 0.1, 0.08, -1)
    for e in (-1, 1):
        abox("#ecebe4", "y", yb0, e * 0.66, 0.0, 0.2, 0.1, 2.95, -1)
    abox("#ecebe4", "y", yb0, 0.0, 2.88, 1.5, 0.12, 0.18, -1)
    for x in (-2.6, 2.6):
        window(x, yb0, 0.9, 1.1, 1.9, frame="#ecebe6", glass=GLASS, bars=(1, 2), sill=PALE)
        abox(PALE, "y", yb0, x, 2.8, 1.4, 0.06, 0.25, -1)
    # sides and back
    for s in (-1, 1):
        for y in (0.0, 2.3):
            lean_win("x", s * W / 2, y, 0.9, 1.0, 1.8, s, head=PALE)
    for x in (-2.2, 2.2):
        lean_win("y", yb1, x, 0.9, 1.0, 1.8, 1, head=PALE)
    # chimney
    box(BRICK, 0.0, 1.9, H, 0.9, 0.6, 3.0)
    box(PALE, 0.0, 1.9, H + 3.0, 1.05, 0.75, 0.15)
    for dx in (-0.2, 0.2):
        cyl("#9a5a3c", dx, 1.9, H + 3.15, 0.45, 0.12, 8)
    return finish("dockyard_guard_house", cam=(-0.8, -1.2, 0.5), lens=50)


# ---------------------------------------------------------------- Fort Amherst bastion with sally port

def fort_amherst_bastion():
    """A brick bastion salient: two battered faces 22 m long meeting at 100 degrees, stone cordon, brick
    parapet with two embrasures per face, grass rampart behind, and a round-arched sally port with an iron
    gate in the left face. Salient points -y (game +z); origin at the salient, ground level."""
    # The faces and rampart reach DEP below the origin: on its hillside the ground at the face ends is ~9 m
    # above the salient's, so the model is set high (see the doc) and the salient foot shows below 0.
    H, L, DEP = 7.0, 22.0, -4.0     # wall height, face length, foot of the faces
    BAT = 1.14 / 8.0 * (H - DEP)    # batter (1.14 m over 8 m) at z=DEP
    BR = BRICK_RED
    half = math.radians(50)
    dl = Vector((-math.sin(half), math.cos(half)))     # along the left face, away from the salient
    dr = Vector((math.sin(half), math.cos(half)))
    nl = Vector((-math.cos(half), -math.sin(half)))    # outward normals
    nr = Vector((math.cos(half), -math.sin(half)))
    S = Vector((0.0, 0.0))
    A, B = S + dl * L, S + dr * L
    Sb = S + (nl + nr) * (BAT / (1 + nl.dot(nr)))
    Ab, Bb = A + nl * BAT, B + nr * BAT
    back = A.y + 10.0
    foot = back + 14.0 / 8.0 * (H - DEP)

    def v3(p, z):
        return (p.x, p.y, z)

    # brick faces
    oface(BR, [v3(Sb, DEP), v3(Ab, DEP), v3(A, H), v3(S, H)], (nl.x, nl.y, 0.1))
    oface(BR, [v3(Bb, DEP), v3(Sb, DEP), v3(S, H), v3(B, H)], (nr.x, nr.y, 0.1))
    # grass rampart: top, back slope, flanks
    At2, Bt2 = Vector((A.x, back)), Vector((B.x, back))
    oface("ch_lawn", [v3(A, H), v3(S, H), v3(B, H), v3(Bt2, H), v3(At2, H)], (0, 0, 1))
    oface("ch_lawn", [v3(At2, H), v3(Bt2, H), (B.x, foot, DEP), (A.x, foot, DEP)], (0, 0.5, 1))
    oface("ch_lawn", [v3(Ab, DEP), v3(A, H), v3(At2, H), (A.x, foot, DEP)], (-1, 0, 0))
    oface("ch_lawn", [v3(Bb, DEP), (B.x, foot, DEP), v3(Bt2, H), v3(B, H)], (1, 0, 0))
    gun_spots = []
    for P, d, n in ((S, dl, nl), (S, dr, nr)):
        ang = math.atan2(d.y, d.x)
        m = P + d * (L / 2) + n * 0.12
        box(STONE, m.x, m.y, H - 0.4, L + 0.6, 0.4, 0.32, ang)
        for t0, t1 in ((0.0, 0.29), (0.39, 0.61), (0.71, 1.0)):
            c = P + d * (L * (t0 + t1) / 2) - n * 0.6
            box(BR, c.x, c.y, H, L * (t1 - t0), 1.2, 1.25, ang)
            box(STONE, c.x, c.y, H + 1.25, L * (t1 - t0) + 0.05, 1.35, 0.15, ang)
        for t in (0.34, 0.66):
            g = P + d * (L * t) - n * 3.2
            gun_spots.append((round(g.x, 2), round(g.y, 2), H, round(math.degrees(math.atan2(n.y, n.x)), 1)))
    # sally port, built square to -y then turned into the left face
    since = snap()
    box(BR, 0, -0.3, DEP, 6.0, 2.6, 5.2 - DEP)
    box(STONE, 0, -0.3, 5.2, 6.3, 2.8, 0.25)
    fr = -1.6
    pts = [(-1.4, fr - 0.01, 0.0), (1.4, fr - 0.01, 0.0)]
    for i in range(9):
        a = math.pi * i / 8
        pts.append((1.4 * math.cos(a), fr - 0.01, 2.4 + 1.4 * math.sin(a)))
    oface(BLACK, pts, (0, -1, 0))
    arch(STONE, 0, fr, 2.4, 1.4, 1.85, 0.15, 8)
    for e in (-1, 1):
        box(STONE, e * 1.625, fr - 0.075, 0.0, 0.45, 0.15, 2.4)
    box(STONE, 0, fr - 0.1, 3.65, 0.45, 0.2, 0.6)
    for x in (-1.05, -0.52, 0.0, 0.52, 1.05):
        top = 2.4 + math.sqrt(max(1.4 ** 2 - x * x, 0.0)) - 0.05
        beam(IRON, (x, fr + 0.05, 0.0), (x, fr + 0.05, top), 0.035, verts=4)
    for z in (0.9, 2.1):
        box(IRON, 0, fr + 0.05, z, 2.8, 0.06, 0.08)
    M = A * 0.5 + S * 0.5
    move_new(since, Matrix.Translation((M.x, M.y, 0.0)) @ Matrix.Rotation(math.atan2(nl.x, -nl.y), 4, "Z"))
    note("fort_amherst_bastion: gun spots behind embrasures (local x, y, z, facing deg in Blender plan): %s" % gun_spots)
    note("fort_amherst_bastion: sally port centre local (%.2f, %.2f), opening 2.8 x 3.8 m" % (M.x + nl.x * 1.6, M.y + nl.y * 1.6))
    return finish("fort_amherst_bastion", cam=(0.35, -1.0, 0.5), lens=40, zoom=1.0)


# ---------------------------------------------------------------- slipway apron tile

def slipway_apron():
    """20 x 20 m of granite setts with a granite gutter down the middle (repeats along x). Top at z=0.08."""
    # 3.3 m deep so the tile never shows a gap where it overhangs the lower ground at the slip mouth
    box("ch_paving", 0, 0, -3.22, 20.0, 20.0, 3.3)
    box(STONE, 0, 0, -0.2, 20.0, 0.5, 0.3)
    return finish("slipway_apron", cam=(0.7, -1.0, 0.6), lens=50)


# ---------------------------------------------------------------- props

def capstan():
    """Cast iron dockside capstan, 1.05 m tall: base plate, waisted drum with whelps, drumhead with bar
    sockets."""
    cyl(STONE, 0, 0, -0.1, 0.18, 0.62, 12)
    cyl(IRON, 0, 0, 0.08, 0.1, 0.5, 12, 0.46)
    cyl(IRON, 0, 0, 0.18, 0.37, 0.36, 12, 0.27)
    cyl(IRON, 0, 0, 0.55, 0.3, 0.27, 12, 0.34)
    for i in range(8):
        a = math.tau * i / 8
        box("#30343a", 0.3 * math.cos(a), 0.3 * math.sin(a), 0.2, 0.08, 0.06, 0.62, a)
    cyl("#30343a", 0, 0, 0.85, 0.2, 0.5, 12)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        box(BLACK, 0.49 * math.cos(a), 0.49 * math.sin(a), 0.89, 0.04, 0.12, 0.12, a)
    cyl(IRON, 0, 0, 1.05, 0.06, 0.3, 12, 0.22)
    return finish("capstan", cam=(0.9, -1.2, 0.7), lens=50)


def bollard_dock():
    """Cast iron mooring bollard, 0.72 m: base plate, barrel body, flared cap."""
    cyl(IRON, 0, 0, -0.05, 0.08, 0.32, 12)
    cyl(IRON, 0, 0, 0.03, 0.55, 0.2, 12, 0.17)
    cyl(IRON, 0, 0, 0.58, 0.06, 0.17, 12, 0.25)
    cyl(IRON, 0, 0, 0.64, 0.08, 0.25, 12, 0.12)
    return finish("bollard_dock", cam=(0.9, -1.2, 0.6), lens=50)


def anchor():
    """Admiralty pattern anchor standing on its crown on a low granite plinth, 4.2 m high, stock across y."""
    box(STONE, 0, 0, -0.1, 3.4, 1.2, 0.5)
    C = Vector((0, 0, 2.05))
    R = 1.6
    crown = C + Vector((0, 0, -R))
    beam(IRON, crown + Vector((0, 0, -0.05)), (0, 0, 3.9), 0.1, verts=8)
    for s in (-1, 1):
        prev = None
        for d in (-90, -70, -50, -32):
            a = math.radians(d)
            p = C + Vector((s * R * math.cos(a), 0, R * math.sin(a)))
            if prev is not None:
                beam(IRON, prev, p, 0.085, verts=6)
            prev = p
        a = math.radians(-32)
        tip = prev
        t = Vector((-s * math.sin(a), 0, math.cos(a)))     # along the arm, away from the crown
        nrm = (tip - C).normalized()
        bill = tip + t * 0.25
        pts = [bill, tip - t * 0.25 + nrm * 0.3, tip - t * 0.6, tip - t * 0.25 - nrm * 0.3]
        v = [(p.x, p.y - 0.045, p.z) for p in pts] + [(p.x, p.y + 0.045, p.z) for p in pts]
        mesh(IRON, v, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], recalc=True)
    # stock with ball ends, and the ring
    beam(IRON, (0, -1.7, 3.6), (0, 1.7, 3.6), 0.07, verts=8)
    for s in (-1, 1):
        cyl(IRON, 0, s * 1.7, 3.5, 0.2, 0.12, 8)
    box(IRON, 0, 0, 3.45, 0.32, 0.32, 0.32)
    rc = Vector((0, 0, 4.12))
    pts = [rc + Vector((0.24 * math.cos(math.tau * i / 10), 0, 0.24 * math.sin(math.tau * i / 10))) for i in range(10)]
    for i in range(10):
        beam(IRON, pts[i], pts[(i + 1) % 10], 0.035, verts=4)
    return finish("anchor", cam=(0.8, -1.2, 0.35), lens=50)


def cannon_on_carriage():
    """Georgian naval gun on a truck carriage: stepped oak cheeks, four iron-tyred trucks, tapered barrel
    with trunnions and cascabel. Muzzle points -y (game +z); 2.9 m long."""
    WOOD, BAR = "#7a3b25", "#1e2124"
    prof = [(-0.75, 0.22), (0.8, 0.22), (0.8, 0.55), (0.45, 0.55), (0.45, 0.72), (0.1, 0.72), (0.1, 0.92),
            (-0.75, 0.92)]
    for s in (-1, 1):
        x = s * 0.3
        v = [(x - 0.06, y, z) for y, z in prof] + [(x + 0.06, y, z) for y, z in prof]
        n = len(prof)
        f = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        mesh(WOOD, v, f, recalc=True)
    for y, r in ((-0.55, 0.24), (0.6, 0.2)):
        box(WOOD, 0, y, r - 0.05, 0.95, 0.16, 0.14)
        for s in (-1, 1):
            beam(BAR, (s * 0.37, y, r), (s * 0.5, y, r), r, verts=12)
    box(WOOD, 0, 0.1, 0.24, 0.5, 1.2, 0.1)
    tube(BAR, (0, 0.72, 0.98), (0, -2.0, 0.98), 0.25, 0.15, 14)
    tube(BAR, (0, -1.9, 0.98), (0, -2.1, 0.98), 0.19, 0.19, 14)
    tube(BAR, (0, 0.7, 0.98), (0, 0.85, 0.98), 0.24, 0.1, 10)
    cyl(BAR, 0, 0.93, 0.9, 0.16, 0.08, 8)
    beam(BAR, (-0.38, -0.05, 0.92), (0.38, -0.05, 0.92), 0.07, verts=8)
    box(WOOD, 0, 0.55, 0.62, 0.48, 0.4, 0.14)
    return finish("cannon_on_carriage", cam=(0.9, -1.0, 0.5), lens=50)


def dock_crane():
    """Victorian steam portal crane: four-legged portal (track runs through along x), slewing timber cab
    with chimney and counterweight, lattice jib to the +x side, A-frame and stays, hook. ~19 m to the jib
    head."""
    ST, DK = "#3c4247", "#2a2d30"
    # portal legs, bogies and wheels
    for sx in (-1, 1):
        for sy in (-1, 1):
            beam(ST, (sx * 2.7, sy * 2.7, 0.55), (sx * 2.1, sy * 2.1, 6.05), 0.38)
            box(DK, sx * 2.7, sy * 2.7, 0.15, 1.6, 0.5, 0.5)
            for e in (-1, 1):
                beam(DK, (sx * 2.7 + e * 0.55, sy * 2.7 - 0.12, 0.3), (sx * 2.7 + e * 0.55, sy * 2.7 + 0.12, 0.3),
                     0.3, verts=10)
    # bracing beside the track (planes y = +-) and knee braces across it
    for sy in (-1, 1):
        y0, y1 = sy * 2.62, sy * 2.2
        beam(ST, (-2.6, y0, 1.3), (2.05, y1, 5.6), 0.14)
        beam(ST, (2.6, y0, 1.3), (-2.05, y1, 5.6), 0.14)
        beam(ST, (-2.55, y0, 1.2), (2.55, y0, 1.2), 0.18)
    for sx in (-1, 1):
        for sy in (-1, 1):
            beam(ST, (sx * 2.25, sy * 2.25, 4.4), (sx * 2.1, 0.0, 6.0), 0.14)
    box(ST, 0, 0, 6.0, 4.9, 4.9, 0.6)
    cyl(DK, 0, 0, 6.6, 0.35, 1.8, 16)
    # cab, counterweight, roof, chimney, windows
    box("ch_timber", -0.2, 0, 6.95, 3.4, 3.0, 2.8)
    box(DK, -2.45, 0, 6.95, 1.1, 2.6, 1.7)
    gable_roof("#4a4f55", -1.9, 1.5, -1.5, 1.5, 9.75, 0.7, over=0.2)
    cyl(DK, -1.2, 0.8, 9.5, 2.2, 0.17, 10)
    for y in (-0.8, 0.8):
        fq(GLASS, "x", 1.52, y, 8.1, 0.9, 1.0, 1)
    fq(GLASS, "y", -1.52, 0.4, 8.1, 1.0, 0.9, -1)
    fq("#3a3128", "y", -1.52, -0.9, 6.95, 0.9, 2.0, -1)
    # lattice jib: two booms from foot pins to the head, zig-zag lacing between them
    foot = [Vector((1.4, -0.8, 7.4)), Vector((1.4, 0.8, 7.4))]
    head = Vector((13.6, 0.0, 18.6))
    beam(ST, foot[0], head + Vector((0, -0.12, 0)), 0.26, 0.34)
    beam(ST, foot[1], head + Vector((0, 0.12, 0)), 0.26, 0.34)
    n = 9
    pts = []
    for i in range(n + 1):
        t = i / n
        side = foot[i % 2]
        tip = head + Vector((0, -0.12 if i % 2 == 0 else 0.12, 0))
        pts.append(side.lerp(tip, t))
    for i in range(n):
        beam(ST, pts[i], pts[i + 1], 0.07)
    box(DK, head.x, 0, head.z - 0.35, 0.9, 0.6, 0.6)
    # A-frame and stays
    apex = Vector((-0.7, 0.0, 12.6))
    for y in (-1.0, 1.0):
        beam(ST, (-1.3, y, 9.9), apex, 0.16)
    for y in (-0.15, 0.15):
        beam(DK, apex + Vector((0, y, 0)), head + Vector((0, y, 0.2)), 0.05, verts=4)
    beam(DK, apex, (-2.6, 0, 8.6), 0.08, verts=4)
    # hook
    beam(DK, (head.x, 0, head.z - 0.4), (head.x, 0, 9.4), 0.03, verts=4)
    box("#b08a2e", head.x, 0, 8.7, 0.45, 0.3, 0.7)
    beam(DK, (head.x, 0, 8.7), (head.x + 0.25, 0, 8.3), 0.05, verts=4)
    return finish("dock_crane", cam=(0.3, -1.2, 0.4), lens=40, zoom=1.05)


ALL = [covered_slip, ropery_section, ropery_end, dockyard_guard_house, fort_amherst_bastion, slipway_apron,
       capstan, bollard_dock, anchor, cannon_on_carriage, dock_crane]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    lines = []
    for fn in ALL:
        if want and fn.__name__ not in want:
            continue
        try:
            reset()
            lines.append(fn())
        except Exception:
            lines.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
        with open(LOG, "w") as f:
            f.write("\n".join(lines + NOTES) + "\n")
    with open(LOG, "w") as f:
        f.write("\n".join(lines + NOTES) + "\nDONE\n")
