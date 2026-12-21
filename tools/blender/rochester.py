# Rochester historic kit and a Kentish parish church, all original designs in the spirit of the old city:
#   timber_jettied_house (+ _m mirrored), georgian_clock_building, gatehouse, shopfront_a/b/c,
#   parish_church, lychgate.
# Fronts face Blender -Y (game +Z); origin at ground level on the front wall line, centred in x
# (the church and lychgate are centred on their plan). See docs/ASSETS_ROCHESTER.md for sizes and placement.
#
# Run: blender-launcher.exe --background --python tools/blender/rochester.py [-- name name ...]
# Output and errors go to tools/blender/rochester.log (the launcher drops stdout); "DONE" ends the log.
# Each log line ends with the model's bounding box in game axes (x, z = -Blender y, height).
#
# INTEGRATION (no GDScript here): placement code, collision and material notes are in docs/ASSETS_ROCHESTER.md,
# section "Integration". Shopfront joinery is a flat colour per model (SHOP_PAINT), never tint_wall: in game
# tint_wall is the stock-brick garden wall.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, prism, gable_roof, gable_end, hip_roof, cyl, arch, window, finish, reset

LOG = os.path.join(kit.HERE, "rochester.log")

OAK_BLK = "#1e1c1a"      # tarred black timber
RENDER = "ch_render"     # white limewash infill
TILE = "ch_tile"
RAG = "ch_rag"
DRESS = "ch_greystone"   # freestone dressings
ASHLAR = "ch_ashlar_lt"
BRICK = "ch_brick_red"
OLDBRICK = "ch_brick_old"
SLATE = "ch_slate"
GLASS = "#1b2228"
CREAM = "#efe9d8"
WHITE = "#f2efe6"
LEAD = "#7d8185"
OAK = "#6b5a45"          # weathered oak (lychgate)
DOOR_OAK = "#4a3624"
IRON = "#202224"
Z = Vector((0.0, 0.0, 1.0))


# ------------------------------------------------------------------------------------- helpers

def _face(bm, pts, hint):
    """Add a face through pts, wound so its normal agrees with `hint`."""
    vs = [Vector(p) for p in pts]
    n = Vector((0.0, 0.0, 0.0))
    for i in range(len(vs)):
        a, b = vs[i], vs[(i + 1) % len(vs)]
        n.x += (a.y - b.y) * (a.z + b.z)
        n.y += (a.z - b.z) * (a.x + b.x)
        n.z += (a.x - b.x) * (a.y + b.y)
    if n.dot(Vector(hint)) < 0:
        vs.reverse()
    bm.faces.new([bm.verts.new(v) for v in vs])


def profile(cx, hw, spring, rise, pointed, segs=8):
    """Intrados of an arch from the right springing (cx + hw) over to the left (cx - hw), x decreasing."""
    pts = []
    if pointed:
        R = (hw * hw + rise * rise) / (2.0 * hw)
        tmax = math.acos(max(-1.0, min(1.0, (R - hw) / R)))
        n = max(1, segs // 2)
        right = [(cx + hw - R + R * math.cos(tmax * i / n), spring + R * math.sin(tmax * i / n)) for i in range(n + 1)]
        right[-1] = (cx, spring + rise)
        pts = right + [(2 * cx - x, z) for (x, z) in reversed(right[:-1])]
    else:
        for i in range(segs + 1):
            a = math.pi * i / segs
            pts.append((cx + hw * math.cos(a), spring + rise * math.sin(a)))
    return pts


def pierced_wall(key, x0, x1, yf, yb, z0, ztop, openings):
    """A solid wall block x0..x1, yf..yb (yf the front, -y side), z0..ztop, pierced front to back by arched
    openings: each (cx, hw, spring, rise, pointed, segs), all reaching down to z0."""
    bm = bmesh.new()
    ops = sorted(openings, key=lambda o: o[0])
    xa = x0
    for (cx, hw, spring, rise, pointed, segs) in ops:
        for (y, h) in ((yf, (0, -1, 0)), (yb, (0, 1, 0))):
            # pier left of the opening, then vertical strips over the arch
            _face(bm, [(xa, y, z0), (cx - hw, y, z0), (cx - hw, y, ztop), (xa, y, ztop)], h)
            pr = list(reversed(profile(cx, hw, spring, rise, pointed, segs)))
            for i in range(len(pr) - 1):
                (ax, az), (bx, bz) = pr[i], pr[i + 1]
                _face(bm, [(ax, y, az), (bx, y, bz), (bx, y, ztop), (ax, y, ztop)], h)
        # jambs and soffit
        _face(bm, [(cx - hw, yf, z0), (cx - hw, yb, z0), (cx - hw, yb, spring), (cx - hw, yf, spring)], (1, 0, 0))
        _face(bm, [(cx + hw, yf, z0), (cx + hw, yb, z0), (cx + hw, yb, spring), (cx + hw, yf, spring)], (-1, 0, 0))
        pr = profile(cx, hw, spring, rise, pointed, segs)
        for i in range(len(pr) - 1):
            (ax, az), (bx, bz) = pr[i], pr[i + 1]
            mx, mz = (ax + bx) / 2, (az + bz) / 2
            _face(bm, [(ax, yf, az), (bx, yf, bz), (bx, yb, bz), (ax, yb, az)], (cx - mx, 0, spring - mz))
        # underside of the pier to the left
        if cx - hw - xa > 1e-4:
            _face(bm, [(xa, yf, z0), (cx - hw, yf, z0), (cx - hw, yb, z0), (xa, yb, z0)], (0, 0, -1))
        xa = cx + hw
    for (y, h) in ((yf, (0, -1, 0)), (yb, (0, 1, 0))):
        _face(bm, [(xa, y, z0), (x1, y, z0), (x1, y, ztop), (xa, y, ztop)], h)
    if x1 - xa > 1e-4:
        _face(bm, [(xa, yf, z0), (x1, yf, z0), (x1, yb, z0), (xa, yb, z0)], (0, 0, -1))
    _face(bm, [(x0, yf, z0), (x0, yb, z0), (x0, yb, ztop), (x0, yf, ztop)], (-1, 0, 0))
    _face(bm, [(x1, yf, z0), (x1, yb, z0), (x1, yb, ztop), (x1, yf, ztop)], (1, 0, 0))
    _face(bm, [(x0, yf, ztop), (x1, yf, ztop), (x1, yb, ztop), (x0, yb, ztop)], (0, 0, 1))
    return kit._obj("pierced", bm, key)


def frame_pts(o, n):
    """Wall frame at point o with outward normal n: returns f(du, dz, dn) -> 3D point."""
    o, n = Vector(o), Vector(n).normalized()
    u = Z.cross(n)
    return lambda du, dz, dn=0.0: o + u * du + Z * dz + n * dn


def lancet(o, n, w, h, rise=None, fill=GLASS, stone=DRESS, sill=True, pointed=True, segs=4, surround=0.12):
    """A window (or door) with an arched head laid on a wall face: o is the bottom centre on the face,
    n the outward normal. Glass (or `fill`) flat on the face, stone jambs and arch ring round it."""
    P = frame_pts(o, n)
    hw = w / 2.0
    if rise is None:
        rise = w * 0.85 if pointed else hw
    spring = h - rise
    pr = profile(0.0, hw, spring, rise, pointed, segs)
    bm = bmesh.new()
    _face(bm, [P(-hw, 0, 0.015), P(hw, 0, 0.015)] + [P(x, z, 0.015) for (x, z) in pr], n)
    kit._obj("fill", bm, fill)
    if not stone:
        return
    s = surround
    po = profile(0.0, hw + s / 2, spring, rise + s / 2, pointed, segs)
    jw, jd = (0.09, s) if abs(Vector(n).x) > 0.5 else (s, 0.09)
    for e in (-1, 1):
        beam(stone, P(e * (hw + s / 2), -0.02, 0.04), P(e * (hw + s / 2), spring, 0.04), jw, jd)
    for i in range(len(po) - 1):
        (ax, az), (bx, bz) = po[i], po[i + 1]
        a, b = P(ax, az, 0.04), P(bx, bz, 0.04)
        d = (b - a).normalized()
        beam(stone, a - d * s * 0.3, b + d * s * 0.3, 0.09, s)
    if sill:
        beam(stone, P(-hw - s - 0.05, -0.06, 0.07), P(hw + s + 0.05, -0.06, 0.07), 0.13, 0.14)


def ring_merlons(x0, x1, y0, y1, z, h=0.8, t=0.4, mw=0.7, gap=0.55, key=DRESS):
    """Battlements round a rectangle: merlons on each edge, corners always solid."""
    for (a, b, fixed, along_x) in ((x0, x1, y0, True), (x0, x1, y1, True), (y0, y1, x0, False), (y0, y1, x1, False)):
        L = b - a
        n = max(2, int(round((L + gap) / (mw + gap))))
        step = (L - mw) / (n - 1)
        for i in range(n):
            c = a + mw / 2 + i * step
            if along_x:
                box(key, c, fixed + (t / 2 if fixed == y0 else -t / 2), z, mw, t, h)
            else:
                box(key, fixed + (t / 2 if fixed == x0 else -t / 2), c, z, t, mw, h)


def mirror_x():
    """Mirror everything in the scene across x = 0 (for the handed variant)."""
    for ob in bpy.context.scene.objects:
        if ob.type != "MESH":
            continue
        for v in ob.data.vertices:
            v.co.x = -v.co.x
        kit._flip(ob)


def coping(key, a, b, w=0.4, h=0.18):
    beam(key, a, b, w, h)


# ------------------------------------------------------------------------------------- timber jettied house

def _jettied(mirror=False):
    """Two-storey timber-framed house, 6 m wide and 8 m deep, the upper floor and gable jettied 0.55 m over
    the street; black oak frame, white limewash, steep clay-tiled roof with its gable to the street."""
    W, D, J = 6.0, 8.0, 0.55
    hw = W / 2
    G1, Z1, EAVE, RISE = 2.85, 3.08, 5.9, 4.1
    t = 0.18
    # ground floor body, brick plinth
    box(RENDER, 0, D / 2, -0.4, W, D, Z1 + 0.4)
    box(OLDBRICK, 0, D / 2 - 0.03, -0.4, W + 0.06, D + 0.06, 0.75)
    # upper floor jettied forward
    box(RENDER, 0, (D - J) / 2, Z1, W, D + J, EAVE - Z1)
    # jetty: bressummer, joist ends, a dragon-carved bracket at each end
    box(OAK_BLK, 0, -J + 0.09, G1, W + 0.04, 0.24, Z1 - G1 + 0.05)
    nj = 13
    for i in range(nj):
        x = -hw + 0.22 + i * (W - 0.44) / (nj - 1)
        box(OAK_BLK, x, -J / 2, G1 - 0.16, 0.13, J, 0.16)
    for e in (-1, 1):
        beam(OAK_BLK, (e * (hw - 0.09), -0.02, 1.95), (e * (hw - 0.09), -J + 0.1, G1 - 0.02), 0.16, 0.16)
    # ground floor frame: posts, sill beam, rail at window head
    for x in (-hw + t / 2, -0.05, hw - t / 2):
        box(OAK_BLK, x, -0.03, 0.35, t, 0.06, G1 - 0.35)
    box(OAK_BLK, 0, -0.04, 0.35, W, 0.08, t)
    box(OAK_BLK, 0, -0.03, 2.35, W, 0.06, 0.14)
    # ground floor: wide shop-style window on the left, plank door on the right
    window(-1.55, 0.0, 0.85, 2.5, 1.35, frame=OAK_BLK, glass=GLASS, bars=(3, 1), sill=OAK_BLK)
    dx = 1.55
    box("tint_door", dx, -0.02, 0.0, 1.0, 0.04, 2.15)
    for e in (-1, 1):
        box(OAK_BLK, dx + e * 0.56, -0.045, 0.0, 0.12, 0.09, 2.3)
    box(OAK_BLK, dx, -0.045, 2.15, 1.24, 0.09, 0.15)
    box("#6e6a62", dx, -0.25, -0.05, 1.3, 0.5, 0.2)
    # upper floor: close studding with a middle rail, two leaded casements, curved braces at the corners
    yf = -J
    win = [(-1.45, 1.5), (1.45, 1.5)]
    zw0, zw1 = 3.55, 4.75
    box(OAK_BLK, 0, yf - 0.03, Z1, W, 0.06, 0.16)
    box(OAK_BLK, 0, yf - 0.03, zw0 - 0.14, W, 0.06, 0.14)
    box(OAK_BLK, 0, yf - 0.03, zw1, W, 0.06, 0.14)
    box(OAK_BLK, 0, yf - 0.03, EAVE - 0.2, W, 0.06, 0.2)
    for x in (-hw + t / 2, hw - t / 2):
        box(OAK_BLK, x, yf - 0.03, Z1, t, 0.06, EAVE - Z1)
    xs = [-hw + 0.55 + i * 0.5 for i in range(int((W - 1.1) / 0.5) + 1)]
    for x in xs:
        inwin = any(abs(x - c) < w / 2 + 0.12 for (c, w) in win)
        if inwin:
            # short studs below and above the windows only
            box(OAK_BLK, x, yf - 0.03, Z1 + 0.16, 0.12, 0.06, zw0 - 0.14 - Z1 - 0.16)
            box(OAK_BLK, x, yf - 0.03, zw1 + 0.14, 0.12, 0.06, EAVE - 0.2 - zw1 - 0.14)
        else:
            box(OAK_BLK, x, yf - 0.03, Z1 + 0.16, 0.12, 0.06, EAVE - 0.2 - Z1 - 0.16)
    for (c, w) in win:
        window(c, yf, zw0, w, zw1 - zw0, frame=OAK_BLK, glass=GLASS, bars=(2, 2), depth=0.08)
    # gable: limewash triangle, jettied a little further, with studs, collar and bargeboards
    GJ = 0.2
    yg = yf - GJ
    box(OAK_BLK, 0, yg + 0.1, EAVE - 0.05, W + 0.1, 0.24, 0.22)
    gable_end(RENDER, yg + 0.15, -hw, hw, EAVE - 0.16, RISE, 0.3, axis="y")
    zc = EAVE + RISE * 0.45
    cw = hw * (1 - 0.45)
    box(OAK_BLK, 0, yg - 0.03, zc, 2 * cw, 0.06, 0.14)
    for x in (-1.75, -0.9, 0.9, 1.75):
        top = EAVE + (RISE - 0.05) * (1 - abs(x) / hw) - 0.3
        box(OAK_BLK, x, yg - 0.03, EAVE, 0.12, 0.06, top - EAVE - 0.17)
    window(0, yg, zc + 0.2, 0.75, 0.75, frame=OAK_BLK, glass=GLASS, bars=(1, 1), depth=0.08)
    window(0, yg, EAVE + 0.45, 1.3, 0.85, frame=OAK_BLK, glass=GLASS, bars=(2, 1), depth=0.08)
    # steep tiled roof, ridge running back from the street, overhanging the gable over the jetty
    gable_roof(TILE, -hw, hw, yg, D, EAVE, RISE, over=0.35, xover=0.3, axis="y")
    for e in (-1, 1):
        beam(OAK_BLK, (e * (hw + 0.36), yg - 0.33, EAVE - 0.35 * RISE / hw - 0.05),
             (0, yg - 0.33, EAVE + RISE - 0.1), 0.06, 0.3)
    # rear gable wall
    gable_end(RENDER, D - 0.15, -hw, hw, EAVE - 0.16, RISE, 0.3, axis="y")
    # side walls: corner posts, wall plate, middle post and one brace each side
    for e in (-1, 1):
        x = e * (hw + 0.03)
        box(OAK_BLK, x, D / 2 - J / 2, EAVE - 0.2, 0.06, D + J, 0.2)
        box(OAK_BLK, x, D / 2 - J / 2, Z1, 0.06, D + J, 0.16)
        for y in (D * 0.5, D - 0.1):
            box(OAK_BLK, x, y, Z1, 0.06, 0.18, EAVE - Z1)
        beam(OAK_BLK, (x, D * 0.5 - 0.1, Z1 + 0.2), (x, D * 0.5 - 1.6, EAVE - 0.25), 0.06, 0.14)
    # brick chimney stack through the rear slope, with two pots
    cxh = 1.3
    zr = EAVE + RISE * (1 - cxh / hw)
    box(OLDBRICK, cxh, D - 2.0, EAVE, 0.9, 0.7, zr - EAVE + 1.7)
    box(OLDBRICK, cxh, D - 2.0, zr + 1.55, 1.05, 0.85, 0.15)
    for e in (-1, 1):
        cyl("#b4563c", cxh + e * 0.2, D - 2.0, zr + 1.7, 0.45, 0.11, 8)
    if mirror:
        mirror_x()
    return finish("timber_jettied_house_m" if mirror else "timber_jettied_house", cam=(0.9, -1.3, 0.55), lens=50)


def timber_jettied_house():
    return _jettied(False)


def timber_jettied_house_m():
    return _jettied(True)


# ------------------------------------------------------------------------------------- Georgian clock building

def georgian_clock_building():
    """Three-bay Georgian town building, 12 m wide and 11 m deep: arcaded ashlar ground floor, red brick
    upper floor with tall sashes and stone quoins, modillion cornice, parapet with a central pediment, a
    hipped slate roof behind, and a double-faced clock on a scrolled iron bracket over the pavement."""
    W, D = 12.0, 11.0
    hw = W / 2
    G, TOP, CORN = 4.3, 9.0, 9.35
    # ground floor arcade: three round arches in a rusticated ashlar slab, the body set behind
    ops = [(cx, 1.3, 2.45, 1.3, False, 10) for cx in (-4.0, 0.0, 4.0)]
    pierced_wall(ASHLAR, -hw, hw, 0.0, 0.7, -0.4, G, ops)
    box(ASHLAR, 0, D / 2 + 0.35, -0.4, W, D - 0.7, G + 0.4)
    for z in (0.55, 1.25, 1.95):
        for (xa, xb) in ((-hw, -5.3), (-2.7, -1.3), (1.3, 2.7), (5.3, hw)):
            box("#cbbf9f", (xa + xb) / 2, -0.01, z, xb - xa, 0.02, 0.05)
    for (cx, a, b, c, d, e) in ops:
        # keystone, fanlight glazing and a stallriser or door in each arch
        box(DRESS, cx, -0.06, 2.45 + 1.3 - 0.05, 0.42, 0.14, 0.55)
        lancet((cx, 0.45, 0.55 if cx != 0 else 0.0), (0, -1, 0), 2.6, 2.45 + 1.3 - (0.55 if cx != 0 else 0.0),
               rise=1.3, fill=GLASS, stone=None, pointed=False)
        box(WHITE, cx, 0.42, 2.4, 2.6, 0.06, 0.1)
        box(WHITE, cx, 0.42, 2.45, 0.08, 0.06, 1.25)
        if cx == 0:
            box("tint_door", cx, 0.42, 0.0, 1.5, 0.06, 2.4)
            box(WHITE, cx, 0.40, 0.0, 0.06, 0.06, 2.4)
        else:
            box(ASHLAR, cx, 0.58, -0.4, 2.6, 0.25, 0.95)
            for e in (-0.43, 0.43):
                box(WHITE, cx + e, 0.42, 0.55, 0.06, 0.06, 1.85)
    # first-floor band and the brick upper storey
    box(DRESS, 0, D / 2 - 0.12, G - 0.05, W + 0.24, D + 0.24, 0.3)
    box(BRICK, 0, D / 2, G + 0.25, W, D, TOP - G - 0.25)
    # quoins
    for ex in (-1, 1):
        for k in range(8):
            z = G + 0.3 + k * 0.58
            wq = 0.75 if k % 2 == 0 else 0.5
            box(DRESS, ex * (hw - wq / 2 + 0.03), -0.03, z, wq, 0.06, 0.5)
            box(DRESS, ex * (hw + 0.03), wq / 2 - 0.03, z, 0.06, wq, 0.5)
    # three tall sashes with architraves; the centre one under a segmental pediment
    for cx in (-4.0, 0.0, 4.0):
        window(cx, 0.0, 5.15, 1.35, 2.55, frame=WHITE, bars=(1, 2), sill=DRESS)
        for e in (-1, 1):
            box(DRESS, cx + e * 0.8, -0.04, 5.05, 0.2, 0.08, 2.75)
        box(DRESS, cx, -0.04, 7.7, 1.8, 0.08, 0.22)
        box(DRESS, cx, -0.1, 7.92, 2.0, 0.2, 0.1)
    gable_end(DRESS, -0.12, -1.05, 1.05, 8.02, 0.45, 0.16, axis="y")
    # cornice with modillions, parapet with balusters panel, central pediment
    box(DRESS, 0, D / 2 - 0.2, TOP, W + 0.5, D + 0.4, CORN - TOP)
    for i in range(23):
        box(DRESS, -hw + 0.25 + i * (W - 0.5) / 22, -0.12, TOP - 0.14, 0.12, 0.24, 0.14)
    box(BRICK, 0, D / 2, CORN, W, D, 0.85)
    box(DRESS, 0, D / 2, CORN + 0.85, W + 0.12, D + 0.12, 0.12)
    gable_end(DRESS, 0.1, -2.6, 2.6, CORN + 0.97, 1.3, 0.3, axis="y")
    for e in (-1, 1):
        coping(DRESS, (e * 2.75, 0.02, CORN + 0.92), (0, 0.02, CORN + 0.97 + 1.42), 0.3, 0.14)
    cyl(DRESS, 0, 0.1, CORN + 2.35, 0.35, 0.18, 8)
    hip_roof(SLATE, -hw + 0.4, hw - 0.4, 0.4, D - 0.4, CORN + 0.6, 2.4, over=0.0)
    # chimneys on the party walls
    for e in (-1, 1):
        box(BRICK, e * (hw - 0.5), D * 0.55, CORN, 0.8, 1.6, 3.6)
        box(DRESS, e * (hw - 0.5), D * 0.55, CORN + 3.6, 0.95, 1.75, 0.15)
    # the bracket clock: double-faced, hung out over the pavement on a scrolled iron bracket
    # hung between the left and centre windows
    X, yc, zc = -2.0, -2.1, 7.2
    beam("#1f3a2e", (X - 0.17, yc, zc), (X + 0.17, yc, zc), 0.86, verts=20)
    beam("#d6b14a", (X - 0.2, yc, zc), (X + 0.2, yc, zc), 0.8, verts=20)
    beam(WHITE, (X - 0.22, yc, zc), (X + 0.22, yc, zc), 0.72, verts=20)
    for sx in (-1, 1):
        x = X + sx * 0.235
        for k in range(12):
            a = 2 * math.pi * k / 12
            r0, r1 = (0.58, 0.68) if k % 3 else (0.52, 0.68)
            beam(IRON, (x, yc + r0 * math.cos(a), zc + r0 * math.sin(a)), (x, yc + r1 * math.cos(a), zc + r1 * math.sin(a)), 0.02, 0.035)
        beam(IRON, (x, yc, zc), (x, yc + 0.2, zc + 0.3), 0.02, 0.05)
        beam(IRON, (x, yc, zc), (x, yc - 0.45, zc + 0.12), 0.02, 0.04)
    box("#1f3a2e", X, yc, zc + 0.8, 0.36, 0.5, 0.3)
    cyl("#d6b14a", X, yc, zc + 1.1, 0.25, 0.07, 8)
    cyl("#d6b14a", X, yc, zc + 1.35, 0.14, 0.12, 8, r_top=0.02)
    box("#1f3a2e", X, yc, zc - 1.05, 0.3, 0.4, 0.25)
    cyl("#d6b14a", X, yc, zc - 1.25, 0.2, 0.05, 8)
    # bracket: wall plate, top arm, diagonal strut, scroll
    box(IRON, X, -0.04, zc - 1.6, 0.4, 0.08, 3.0)
    beam(IRON, (X, -0.05, zc + 1.0), (X, yc, zc + 1.0), 0.09, 0.09)
    beam(IRON, (X, yc, zc + 1.0), (X, yc, zc + 0.86), 0.06, 0.06)
    beam(IRON, (X, -0.05, zc - 1.4), (X, yc + 0.5, zc + 0.98), 0.08, 0.08)
    sc, sr = (X, -1.0, zc + 0.35), 0.38
    prev = None
    for k in range(9):
        a = math.pi * 0.25 + 2 * math.pi * k / 8 * 0.9
        r = sr * (1 - 0.06 * k)
        p = (X, sc[1] + r * math.cos(a), sc[2] + r * math.sin(a))
        if prev:
            beam(IRON, prev, p, 0.05, 0.05)
        prev = p
    return finish("georgian_clock_building", cam=(0.95, -1.25, 0.45), lens=50)


# ------------------------------------------------------------------------------------- gatehouse

def gatehouse():
    """Medieval ragstone precinct gate: 10 m wide, 8 m deep, a round-arched carriage passage with gates
    folded back, a pointed postern, freestone quoins and string courses, battlemented parapet and a stair
    turret rising above it at the back corner."""
    W, D = 10.0, 8.0
    hw = W / 2
    SP, R, MID, TOP = 3.0, 1.75, 5.4, 9.0
    pierced_wall(RAG, -hw, hw, 0.0, D, -0.6, MID, [(0.0, R, SP, R, False, 12)])
    box(RAG, 0, D / 2, MID, W, D, TOP - MID)
    # chamfered plinth and two string courses
    for (z, hgt, out) in ((-0.6, 1.0, 0.12),):
        for (cx, sx) in ((-hw + (hw - R) / 2, hw - R), (hw - (hw - R) / 2, hw - R)):
            box(DRESS, cx, D / 2, z, sx, D + 2 * out, hgt)
        for e in (-1, 1):
            box(DRESS, e * (hw + out / 2), D / 2, z, out, D + 2 * out, hgt)
    for z in (MID, TOP - 0.2):
        box(DRESS, 0, D / 2, z, W + 0.16, D + 0.16, 0.2)
    # quoins on the four corners
    for ex in (-1, 1):
        for ey in (0, 1):
            y = 0.0 if ey == 0 else D
            sy = -1 if ey == 0 else 1
            for k in range(13):
                z = 0.4 + k * 0.66
                wq = 0.7 if k % 2 == 0 else 0.45
                box(DRESS, ex * (hw - wq / 2 + 0.03), y + sy * 0.03, z, wq, 0.06, 0.55)
                box(DRESS, ex * (hw + 0.03), y - sy * (wq / 2 - 0.03), z, 0.06, wq, 0.55)
    # arch rings and hood moulds on both faces
    arch(DRESS, 0.0, 0.0, SP, R, R + 0.38, 0.08, 12)
    arch(DRESS, 0.0, -0.08, SP, R + 0.38, R + 0.55, 0.12, 12)
    arch(DRESS, 0.0, D + 0.08, SP, R, R + 0.38, 0.08, 12)
    for e in (-1, 1):
        box(DRESS, e * (R + 0.19), -0.04, -0.6, 0.38, 0.08, SP + 0.6)
        box(DRESS, e * (R + 0.19), D + 0.04, -0.6, 0.38, 0.08, SP + 0.6)
        box(DRESS, e * (R + 0.46), -0.14, SP - 0.12, 0.3, 0.14, 0.14)
    # oak gates folded back against the passage walls, and setts underfoot
    for e in (-1, 1):
        box(DOOR_OAK, e * (R - 0.08), 2.4, 0.0, 0.12, 1.7, 3.1)
        for z in (0.5, 1.5, 2.5):
            box(IRON, e * (R - 0.15), 2.4, z, 0.03, 1.66, 0.08)
    box("ch_paving", 0, D / 2, -0.02, 2 * R, D, 0.04)
    # postern with a pointed head on the front
    lancet((-3.6, 0.0, 0.0), (0, -1, 0), 1.0, 2.5, fill=DOOR_OAK, sill=False, segs=4, surround=0.16)
    # upper floor: two pairs of lancets front and back, a canopied statue niche over the arch
    for (y, n) in ((0.0, (0, -1, 0)), (D, (0, 1, 0))):
        for cx in (-3.2, -2.5, 2.5, 3.2):
            lancet((cx, y, 6.3), n, 0.48, 1.7, segs=4, surround=0.1)
    lancet((0.0, 0.0, 6.0), (0, -1, 0), 0.9, 2.2, fill="#6f6a5e", sill=True, segs=4, surround=0.14)
    box(DRESS, 0, -0.18, 5.95, 0.7, 0.36, 0.12)
    lancet((0.0, D, 6.0), (0, 1, 0), 1.1, 2.0, segs=4, surround=0.12)
    # battlemented parapet with a lead flat behind
    box(RAG, 0, D / 2, TOP, W, D, 0.7)
    box(LEAD, 0, D / 2, TOP + 0.7, W - 0.9, D - 0.9, 0.06)
    # the parapet top is a thin solid; merlons stand on its outer edge
    ring_merlons(-hw, hw, 0.0, D, TOP + 0.7, h=0.85, t=0.45, mw=0.75, gap=0.6, key=RAG)
    for (a, b) in (((-hw, 0), (hw, 0)), ((-hw, D), (hw, D)), ((-hw, 0), (-hw, D)), ((hw, 0), (hw, D))):
        coping(DRESS, (a[0], a[1], TOP + 0.75), (b[0], b[1], TOP + 0.75), 0.5, 0.1)
    # stair turret on the rear corner
    tx, ty = hw - 0.8, D - 0.8
    cyl(RAG, tx, ty, -0.6, TOP + 3.2, 1.35, 8)
    cyl(DRESS, tx, ty, TOP + 2.6, 0.18, 1.45, 8)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        box(RAG, tx + 1.1 * math.cos(a), ty + 1.1 * math.sin(a), TOP + 2.6, 0.6, 0.6, 0.75, a)
    for z in (2.4, 5.0, 7.6):
        lancet((tx + 1.36, ty, z), (1, 0, 0), 0.22, 0.8, segs=2, surround=0.08, sill=False)
    return finish("gatehouse", cam=(0.85, -1.3, 0.45), lens=50)


# ------------------------------------------------------------------------------------- shopfronts

# Painted joinery colour (fascia, pilasters, stallrisers, backing board, sign) of the shopfront being built.
# Not "tint_wall": in game tint_wall is the stock-brick garden wall (LmChatham.BLENDER_MATS maps it to
# ch_stock_g and HouseKit's tinted shader draws it as brick), which would turn the joinery into brickwork.
# Each shopfront has its own flat heritage colour instead; override that surface per instance for variety.
SHOP_PAINT = {"shopfront_a": "#2f4a3a", "shopfront_b": "#22304a", "shopfront_c": "#5c2126"}
_paint = SHOP_PAINT["shopfront_a"]


def _set_paint(name):
    global _paint
    _paint = SHOP_PAINT[name]


def _shop_frame(frame, cons=CREAM, cornice=CREAM):
    """Pilasters, consoles, fascia (_paint) and cornice of a 5 m shopfront standing on a wall at y=0."""
    # backing board, so no building wall shows between the joinery
    box(_paint, 0, -0.01, 0.0, 4.5, 0.02, 3.1)
    for e in (-1, 1):
        box(_paint, e * 2.35, -0.17, 0.0, 0.3, 0.34, 3.05)
        box(frame, e * 2.35, -0.2, 0.0, 0.36, 0.4, 0.25)
        box(frame, e * 2.35, -0.35, 2.7, 0.34, 0.04, 0.1)
        # console bracket at the fascia ends
        box(cons, e * 2.35, -0.24, 3.05, 0.3, 0.48, 0.62)
        box(cons, e * 2.35, -0.3, 2.85, 0.22, 0.32, 0.2)
    box(_paint, 0, -0.14, 3.08, 4.4, 0.28, 0.6)
    box(frame, 0, -0.3, 3.04, 4.4, 0.06, 0.06)
    box(frame, 0, -0.3, 3.62, 4.4, 0.06, 0.06)
    box(cornice, 0, -0.26, 3.68, 5.3, 0.52, 0.12)
    box(cornice, 0, -0.2, 3.8, 5.1, 0.4, 0.1)
    box(LEAD, 0, -0.18, 3.9, 5.1, 0.36, 0.03)


def _shop_window(x0, x1, yg, z0, z1, frame, bars=1, transom=2.45, top_bars=None):
    """A display window from x0 to x1 on line yg: stallriser panel under, glass, mullions and transom."""
    w = x1 - x0
    cx = (x0 + x1) / 2
    box(_paint, cx, yg / 2, 0.0, w, -yg + 0.02, z0)
    box(frame, cx, yg - 0.02, z0 - 0.06, w + 0.04, 0.12, 0.08)
    box(frame, cx, yg - 0.03, z0 * 0.25, w - 0.3, 0.02, 0.04)
    box(frame, cx, yg - 0.03, z0 * 0.8, w - 0.3, 0.02, 0.04)
    box(GLASS, cx, yg + 0.02, z0, w, 0.04, z1 - z0)
    for x in (x0 + 0.04, x1 - 0.04):
        box(frame, x, yg - 0.01, z0, 0.08, 0.1, z1 - z0)
    box(frame, cx, yg - 0.01, z1 - 0.06, w, 0.1, 0.08)
    for i in range(1, bars + 1):
        box(frame, x0 + w * i / (bars + 1), yg - 0.01, z0, 0.06, 0.08, z1 - z0)
    if transom:
        box(frame, cx, yg - 0.01, transom, w, 0.09, 0.08)
        tb = top_bars if top_bars is not None else bars * 2 + 1
        for i in range(1, tb + 1):
            box(frame, x0 + w * i / (tb + 1), yg - 0.01, transom, 0.04, 0.07, z1 - transom)


def _recessed_door(cx, wd, yg, ydoor, z1, frame, half_glazed=True):
    """A door set back from the window line, with splayed glazed reveals and a fanlight."""
    box("tint_door", cx, ydoor - 0.02, 0.05, wd, 0.04, 2.15)
    if half_glazed:
        box(GLASS, cx, ydoor - 0.045, 1.05, wd - 0.3, 0.02, 0.95)
    box(frame, cx, ydoor - 0.03, 2.2, wd + 0.1, 0.08, 0.1)
    box(GLASS, cx, ydoor - 0.01, 2.3, wd, 0.04, z1 - 2.3)
    box(frame, cx, (yg + ydoor) / 2, 0.0, wd + 0.8, ydoor - yg, 0.05)
    box(frame, cx, (yg - 0.02 + ydoor) / 2, z1 - 0.06, wd + 0.8, ydoor - yg + 0.04, 0.08)
    for e in (-1, 1):
        a = (cx + e * (wd / 2 + 0.4), yg)
        b = (cx + e * wd / 2, ydoor)
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        box(GLASS, mx, my, 0.55, L, 0.03, z1 - 0.6, ang)
        box(_paint, mx, my, 0.0, L, 0.06, 0.55, ang)
        box(frame, b[0], b[1] - 0.03, 0.0, 0.08, 0.08, z1)


def shopfront_a():
    """Victorian shopfront: central recessed door between two display windows, consoles and cornice."""
    _set_paint("shopfront_a")
    fr = CREAM
    _shop_frame(fr)
    yg, z1 = -0.24, 3.02
    _shop_window(-2.2, -0.85, yg, 0.6, z1, fr, bars=1, transom=2.45, top_bars=3)
    _shop_window(0.85, 2.2, yg, 0.6, z1, fr, bars=1, transom=2.45, top_bars=3)
    _recessed_door(0.0, 0.9, yg, -0.02, z1, fr)
    # wall-mounted hanging-sign bracket over the right pilaster
    beam(IRON, (2.35, -0.36, 3.3), (2.35, -1.2, 3.3), 0.04, 0.04)
    box(_paint, 2.35, -0.85, 2.7, 0.04, 0.55, 0.5)
    return finish("shopfront_a", cam=(0.7, -1.4, 0.35), lens=50)


def shopfront_b():
    """Late-Victorian shopfront: door to one side, one wide window with arched glazing heads, a blind box
    under the fascia and a fanlit side door to the rooms above."""
    _set_paint("shopfront_b")
    fr = WHITE
    _shop_frame(fr, cons=WHITE, cornice="#2b2d2f")
    yg, z1 = -0.24, 3.02
    _shop_window(-2.2, 0.75, yg, 0.55, z1, fr, bars=2, transom=None)
    w = 2.95 / 3
    for i in range(3):
        cx = -2.2 + w * (i + 0.5)
        arch(fr, cx, yg - 0.03, 2.35, w / 2 - 0.06, w / 2, 0.06, 8)
        box(fr, cx, yg - 0.01, 2.27, w, 0.08, 0.08)
    _recessed_door(1.6, 0.85, yg, -0.05, z1, fr, half_glazed=False)
    box("#2f4a3a", 0, -0.42, 2.9, 4.4, 0.22, 0.17)
    box("#c8b98d", 0, -0.53, 2.88, 4.3, 0.02, 0.12)
    return finish("shopfront_b", cam=(0.7, -1.4, 0.35), lens=50)


def shopfront_c():
    """Georgian-style shopfront: two shallow canted bow windows with small panes either side of a
    six-panel door under a semicircular fanlight, dentils under the cornice."""
    _set_paint("shopfront_c")
    fr = WHITE
    _shop_frame(fr, cons=WHITE, cornice=WHITE)
    for i in range(30):
        box(fr, -2.15 + i * 4.3 / 29, -0.33, 3.58, 0.07, 0.1, 0.08)
    z0, z1 = 0.7, 2.95
    for cx in (-1.3, 1.3):
        bw, fw, dp = 1.55, 1.0, 0.3
        pts = [(cx - bw / 2, -0.05), (cx - fw / 2, -0.05 - dp), (cx + fw / 2, -0.05 - dp), (cx + bw / 2, -0.05)]
        prism(_paint, pts, 0.0, z0)
        prism(fr, [(x, y - 0.04 if y < -0.1 else y) for (x, y) in pts], z0 - 0.06, z0)
        prism(fr, [(x, y - 0.06 if y < -0.1 else y) for (x, y) in pts], z1, z1 + 0.12)
        segs = [(pts[0], pts[1]), (pts[1], pts[2]), (pts[2], pts[3])]
        for (a, b) in segs:
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            ang = math.atan2(b[1] - a[1], b[0] - a[0])
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            box(GLASS, mx, my, z0, L, 0.03, z1 - z0, ang)
            nb = 2 if L > 0.6 else 1
            ux, uy = math.cos(ang), math.sin(ang)
            nx, ny = uy, -ux
            for k in range(1, nb + 1):
                s = -L / 2 + L * k / (nb + 1)
                box(fr, mx + ux * s + nx * 0.02, my + uy * s + ny * 0.02, z0, 0.04, 0.03, z1 - z0, ang)
            for k in range(1, 4):
                box(fr, mx + nx * 0.02, my + ny * 0.02, z0 + (z1 - z0) * k / 4, L, 0.03, 0.04, ang)
        for (px, py) in pts[1:3]:
            box(fr, px, py, z0, 0.08, 0.08, z1 - z0)
    # door, fanlight and pilaster surround
    box("tint_door", 0, -0.03, 0.05, 0.95, 0.06, 2.2)
    for (zz, hh) in ((0.25, 0.55), (0.95, 0.5), (1.6, 0.5)):
        for e in (-1, 1):
            box("tint_door", e * 0.22, -0.07, zz, 0.32, 0.03, hh)
    box(GLASS, 0, -0.03, 2.3, 0.95, 0.04, 0.5)
    arch(fr, 0, -0.04, 2.3, 0.44, 0.52, 0.06, 8)
    for e in (-1, 1):
        box(fr, e * 0.6, -0.08, 0.0, 0.18, 0.12, 2.8)
    box(fr, 0, -0.08, 2.22, 1.3, 0.12, 0.08)
    box(DRESS, 0, -0.3, -0.05, 1.3, 0.6, 0.12)
    return finish("shopfront_c", cam=(0.7, -1.4, 0.35), lens=50)


# ------------------------------------------------------------------------------------- parish church

def parish_church():
    """Kentish ragstone parish church, about 35 m long: battlemented west tower with a stair turret, nave
    with a south porch, lower chancel, lancet windows, buttresses, steep clay-tiled roofs. Long axis on x,
    tower at -x (west), front of the model (the south side, with the porch) faces -y."""
    # plan (metres): tower x -17.5..-12, nave -12..6.5, chancel 6.5..15.5
    TX0, TX1, TW = -17.5, -12.0, 5.5
    NX0, NX1, NW, NH, NR = -12.0, 6.5, 8.6, 6.4, 5.4
    CX0, CX1, CW, CH, CR = 6.5, 15.5, 6.6, 5.4, 4.1
    TH = 17.2
    ny, cy, ty = NW / 2, CW / 2, TW / 2
    # walls
    box(RAG, (NX0 + NX1) / 2, 0, -0.6, NX1 - NX0, NW, NH + 0.6)
    box(RAG, (CX0 + CX1) / 2, 0, -0.6, CX1 - CX0, CW, CH + 0.6)
    box(RAG, (TX0 + TX1) / 2, 0, -0.6, TX1 - TX0, TW, TH + 0.6)
    # plinths
    box(DRESS, (NX0 + NX1) / 2, 0, -0.6, NX1 - NX0 + 0.2, NW + 0.2, 1.0)
    box(DRESS, (CX0 + CX1) / 2, 0, -0.6, CX1 - CX0 + 0.2, CW + 0.2, 0.9)
    box(DRESS, (TX0 + TX1) / 2, 0, -0.6, TX1 - TX0 + 0.24, TW + 0.24, 1.1)
    # roofs and gables, with stone coping and crosses
    gable_roof(TILE, NX0, NX1, -ny, ny, NH, NR, over=0.4, xover=0.15)
    gable_roof(TILE, CX0, CX1, -cy, cy, CH, CR, over=0.35, xover=0.15)
    gable_end(RAG, NX1 - 0.15, -ny, ny, NH, NR + 0.25, 0.3)
    gable_end(RAG, NX0 + 0.15, -ny, ny, NH, NR + 0.25, 0.3)
    gable_end(RAG, CX1 - 0.15, -cy, cy, CH, CR + 0.25, 0.3)
    for (x, hw_, z, r) in ((NX1 + 0.02, ny, NH, NR), (CX1 + 0.02, cy, CH, CR)):
        for e in (-1, 1):
            coping(DRESS, (x, e * (hw_ + 0.15), z - 0.1), (x, 0, z + r + 0.3), 0.36, 0.2)
        box(DRESS, x, 0, z + r + 0.35, 0.18, 0.18, 1.0)
        box(DRESS, x, 0, z + r + 0.95, 0.18, 0.62, 0.18)
    for e in (-1, 1):
        coping(DRESS, (NX0, e * (ny + 0.15), NH - 0.1), (NX0, e * (ty + 0.05), NH + NR * (1 - ty / ny) + 0.15), 0.36, 0.2)
    # buttresses along the nave and chancel, two-stage
    def buttress(x, y, sgn, h, along_x=True):
        if along_x:
            box(RAG, x, y + sgn * 0.45, -0.6, 0.7, 0.9, h * 0.55 + 0.6)
            box(RAG, x, y + sgn * 0.3, -0.6, 0.62, 0.6, h + 0.6)
            box(DRESS, x, y + sgn * 0.45, h * 0.55, 0.74, 0.94, 0.12)
            box(DRESS, x, y + sgn * 0.3, h, 0.66, 0.64, 0.12)
        else:
            box(RAG, x + sgn * 0.45, y, -0.6, 0.9, 0.7, h * 0.55 + 0.6)
            box(RAG, x + sgn * 0.3, y, -0.6, 0.6, 0.62, h + 0.6)
            box(DRESS, x + sgn * 0.45, y, h * 0.55, 0.94, 0.74, 0.12)
            box(DRESS, x + sgn * 0.3, y, h, 0.64, 0.66, 0.12)
    for sgn in (-1, 1):
        for x in (-5.4, -1.0, 3.2, NX1 - 0.35):
            buttress(x, sgn * ny, sgn, NH - 1.2)
        buttress(CX1 - 0.35, sgn * cy, sgn, CH - 1.0)
        buttress(CX1, sgn * (cy - 0.4), 1, CH - 1.0, along_x=False)
        buttress(10.9, sgn * cy, sgn, CH - 1.2)
    # nave windows: two-light lancets; north side and south side
    for sgn in (-1, 1):
        n = (0, sgn, 0)
        for x in ((-3.2, 1.1, 4.9) if sgn < 0 else (-8.6, -3.2, 1.1, 4.9)):
            for dx in (-0.42, 0.42):
                lancet((x + dx, sgn * ny, 2.2), n, 0.62, 3.0, segs=4, surround=0.12)
        for x in (8.7, 13.2):
            lancet((x, sgn * cy, 1.9), n, 0.7, 2.7, segs=4, surround=0.12)
    # priest's door on the south of the chancel
    lancet((12.1, -cy, 0.0), (0, -1, 0), 0.9, 2.3, fill=DOOR_OAK, sill=False, segs=4, surround=0.15)
    # east window: three stepped lancets under one hood
    for (dy, h) in ((-0.9, 3.0), (0.0, 3.6), (0.9, 3.0)):
        lancet((CX1, dy, 1.8), (1, 0, 0), 0.65, h, segs=4, surround=0.12, sill=(dy == 0.0))
    beam(DRESS, (CX1 + 0.07, -1.45, 1.72), (CX1 + 0.07, 1.45, 1.72), 0.14, 0.14)
    # south porch: ragstone, pointed entrance, gable with coping and cross, oak door to the nave inside
    PX0, PX1, PY = -10.3, -6.7, -ny - 3.8
    pcx = (PX0 + PX1) / 2
    PH, PR = 3.3, 2.3
    pierced_wall(RAG, PX0, PX1, PY, PY + 0.5, -0.6, PH, [(pcx, 0.8, 1.95, 1.05, True, 6)])
    for x in (PX0 + 0.25, PX1 - 0.25):
        box(RAG, x, (PY + 0.5 - ny) / 2, -0.6, 0.5, -ny - PY - 0.5, PH + 0.6)
        box(DRESS, x, (PY + 0.5 - ny) / 2, 0.45, 0.6, -ny - PY - 0.6, 0.12)
    gable_end(RAG, PY + 0.25, PX0, PX1, PH, PR, 0.5, axis="y")
    gable_roof(TILE, PX0, PX1, PY, -ny + 0.3, PH, PR, over=0.25, xover=0.15, axis="y")
    for e in (-1, 1):
        coping(DRESS, (pcx + e * (PX1 - PX0) / 2 + e * 0.12, PY - 0.02, PH - 0.05), (pcx, PY - 0.02, PH + PR + 0.25), 0.34, 0.2)
    box(DRESS, pcx, PY, PH + PR + 0.3, 0.16, 0.16, 0.85)
    box(DRESS, pcx, PY, PH + PR + 0.8, 0.52, 0.16, 0.16)
    for e in (-1, 1):
        beam(DRESS, (pcx + e * 0.95, PY - 0.06, -0.6), (pcx + e * 0.95, PY - 0.06, 1.95), 0.2, 0.12)
    po = profile(pcx, 0.95, 1.95, 1.2, True, 6)
    for i in range(len(po) - 1):
        beam(DRESS, (po[i][0], PY - 0.06, po[i][1]), (po[i + 1][0], PY - 0.06, po[i + 1][1]), 0.12, 0.2)
    lancet((pcx, -ny, 0.0), (0, -1, 0), 1.2, 2.7, fill=DOOR_OAK, sill=False, segs=4, surround=0.15)
    for x in (PX0 + 0.75, PX1 - 0.75):
        box(DRESS, x, (PY + 0.5 - ny) / 2, 0.0, 0.4, -ny - PY - 0.7, 0.45)
    # tower: west door, west window, string courses, belfry lights, battlements, stair turret
    lancet((TX0, 0.0, 0.0), (-1, 0, 0), 1.4, 3.0, fill=DOOR_OAK, sill=False, segs=4, surround=0.2)
    beam(DRESS, (TX0 - 0.12, -1.15, 3.15), (TX0 - 0.12, 1.15, 3.15), 0.16, 0.16)
    lancet((TX0, 0.0, 4.6), (-1, 0, 0), 0.9, 3.0, segs=4, surround=0.14)
    lancet((TX0 + 2.75, -ty, 8.2), (0, -1, 0), 0.35, 1.1, segs=2, surround=0.08, sill=False)
    for z in (4.0, 11.6):
        box(DRESS, (TX0 + TX1) / 2, 0, z, TW + 0.18, TW + 0.18, 0.18)
    LOUV = "#3a3530"
    for (o, n) in (((TX0, 0, 12.6), (-1, 0, 0)), (((TX0 + TX1) / 2, -ty, 12.6), (0, -1, 0)),
                   (((TX0 + TX1) / 2, ty, 12.6), (0, 1, 0)), ((TX1, 0, 12.6), (1, 0, 0))):
        nv = Vector(n)
        u = Z.cross(nv)
        for d in (-0.5, 0.5):
            lancet(Vector(o) + u * d, n, 0.6, 2.1, fill=LOUV, segs=4, surround=0.12, sill=(d < 0))
        # a clock dial on the south face, above the belfry
    box(DRESS, (TX0 + TX1) / 2, -ty - 0.05, 15.0, 1.5, 0.1, 1.5)
    beam(WHITE, ((TX0 + TX1) / 2, -ty - 0.1, 15.75), ((TX0 + TX1) / 2, -ty - 0.16, 15.75), 0.6, verts=16)
    beam(IRON, ((TX0 + TX1) / 2, -ty - 0.17, 15.75), ((TX0 + TX1) / 2 + 0.35, -ty - 0.17, 15.75), 0.03, 0.02)
    beam(IRON, ((TX0 + TX1) / 2, -ty - 0.17, 15.75), ((TX0 + TX1) / 2, -ty - 0.17, 16.2), 0.03, 0.02)
    # corbel table and battlements
    box(DRESS, (TX0 + TX1) / 2, 0, TH - 0.3, TW + 0.3, TW + 0.3, 0.3)
    box(RAG, (TX0 + TX1) / 2, 0, TH, TW + 0.2, TW + 0.2, 0.55)
    box(LEAD, (TX0 + TX1) / 2, 0, TH + 0.55, TW - 0.7, TW - 0.7, 0.05)
    ring_merlons(TX0 - 0.1, TX1 + 0.1, -ty - 0.1, ty + 0.1, TH + 0.55, h=0.85, t=0.4, mw=0.75, gap=0.55, key=RAG)
    for (a, b) in (((TX0 - 0.1, -ty - 0.1), (TX1 + 0.1, -ty - 0.1)), ((TX0 - 0.1, ty + 0.1), (TX1 + 0.1, ty + 0.1)),
                   ((TX0 - 0.1, -ty - 0.1), (TX0 - 0.1, ty + 0.1)), ((TX1 + 0.1, -ty - 0.1), (TX1 + 0.1, ty + 0.1))):
        coping(DRESS, (a[0], a[1], TH + 0.58), (b[0], b[1], TH + 0.58), 0.46, 0.08)
    for (px, py) in ((TX0, -ty), (TX0, ty), (TX1, -ty), (TX1, ty)):
        cyl(DRESS, px + (0.05 if px == TX0 else -0.05), py, TH + 1.4, 0.7, 0.12, 6, r_top=0.02)
    # weathervane
    cyl(IRON, (TX0 + TX1) / 2, 0, TH + 0.6, 2.2, 0.04, 6)
    beam(IRON, ((TX0 + TX1) / 2 - 0.5, 0, TH + 2.5), ((TX0 + TX1) / 2 + 0.6, 0, TH + 2.5), 0.03, 0.18)
    # stair turret on the south-east corner of the tower
    sx, sy = TX1 - 0.3, -ty - 0.3
    cyl(RAG, sx, sy, -0.6, TH + 2.6, 0.95, 8)
    cyl(DRESS, sx, sy, TH + 1.9, 0.15, 1.05, 8)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 8
        box(RAG, sx + 0.78 * math.cos(a), sy + 0.78 * math.sin(a), TH + 2.05, 0.45, 0.35, 0.6, a + math.pi / 2)
    for z in (3.0, 7.0, 11.0):
        lancet((sx, sy - 0.9, z), (0, -1, 0), 0.18, 0.7, segs=2, surround=0.07, sill=False)
    # angle buttresses at the west corners of the tower
    for e in (-1, 1):
        buttress(TX0 + 0.4, e * ty, e, 7.5)
        buttress(TX0, e * (ty - 0.4), -1, 7.5, along_x=False)
    # the plan above runs x -18.4..16.4 (west angle buttresses to east buttresses): move it 1 m east so the
    # model's length is centred on x = 0 and a footprint's bbox centre lines up with it
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            for v in ob.data.vertices:
                v.co.x += 1.0
    return finish("parish_church", cam=(0.75, -1.2, 0.5), lens=45)


# ------------------------------------------------------------------------------------- lychgate

def lychgate():
    """Oak lychgate on low ragstone walls: 3.6 m wide, 2.8 m deep, steep tiled roof with open gables
    showing the truss, benches along the walls and a pair of gates at the back. Path runs along y."""
    hw, hd = 1.8, 1.3
    ZP, RISE = 2.45, 2.0
    for e in (-1, 1):
        box(RAG, e * (hw - 0.17), 0, -0.4, 0.34, 2 * hd + 0.2, 0.95)
        box(DRESS, e * (hw - 0.17), 0, 0.55, 0.42, 2 * hd + 0.28, 0.08)
        # bench plank on the inner side of each wall
        box(OAK, e * (hw - 0.55), 0, 0.42, 0.42, 2 * hd - 0.4, 0.06)
        for y in (-0.8, 0.8):
            box(OAK, e * (hw - 0.55), y, 0.0, 0.08, 0.3, 0.42)
    # posts on the wall tops, sole plates, wall plates and tie beams
    for e in (-1, 1):
        box(OAK, e * (hw - 0.17), 0, 0.63, 0.22, 2 * hd + 0.2, 0.14)
        for y in (-hd + 0.05, 0.0, hd - 0.05):
            box(OAK, e * (hw - 0.17), y, 0.77, 0.2, 0.2, ZP - 0.77)
        box(OAK, e * (hw - 0.17), 0, ZP, 0.24, 2 * hd + 0.6, 0.2)
        for y in (-hd + 0.05, hd - 0.05):
            beam(OAK, (e * (hw - 0.17), y, ZP - 0.75), (e * (hw - 0.17), y + (0.6 if y < 0 else -0.6), ZP), 0.1, 0.1)
    for y in (-hd + 0.05, 0.0, hd - 0.05):
        box(OAK, 0, y, ZP - 0.05, 2 * hw, 0.2, 0.22)
        for e in (-1, 1):
            beam(OAK, (e * (hw - 0.17), y, ZP - 0.6), (e * (hw - 0.9), y, ZP), 0.12, 0.12)
    # open trusses: king post, raking struts, collar
    for y in (-hd + 0.05, hd - 0.05):
        box(OAK, 0, y, ZP + 0.17, 0.18, 0.18, RISE - 0.2)
        for e in (-1, 1):
            beam(OAK, (0, y, ZP + 0.4), (e * 0.7, y, ZP + 0.17 + RISE * 0.4), 0.1, 0.12)
        box(OAK, 0, y, ZP + 0.17 + RISE * 0.45, 2 * hw * 0.38, 0.14, 0.14)
    gable_roof(TILE, -hw, hw, -hd, hd, ZP + 0.17, RISE, over=0.4, xover=0.45, axis="y")
    for y in (-hd - 0.45, hd + 0.45):
        for e in (-1, 1):
            beam(OAK, (e * (hw + 0.42), y, ZP + 0.17 - 0.4 * RISE / hw - 0.05), (0, y, ZP + 0.17 + RISE - 0.08), 0.06, 0.28)
    box(TILE, 0, 0, ZP + 0.17 + RISE - 0.05, 0.22, 2 * hd + 0.95, 0.2)
    # gates closing the churchyard side
    for e in (-1, 1):
        gx = e * 0.75
        for z in (0.25, 0.95):
            box(OAK, gx, hd - 0.05, z, 1.4, 0.06, 0.1)
        for k in range(6):
            box(OAK, gx - 0.6 + k * 0.24, hd - 0.05, 0.1, 0.07, 0.05, 1.05 + (0.08 if k % 2 else 0))
        beam(OAK, (gx - e * 0.65, hd - 0.05, 0.3), (gx + e * 0.65, hd - 0.05, 0.95), 0.07, 0.05)
    box("ch_paving", 0, 0, -0.02, 2 * hw - 0.7, 2 * hd + 0.6, 0.04)
    return finish("lychgate", cam=(0.9, -1.25, 0.5), lens=50)


ALL = [timber_jettied_house, timber_jettied_house_m, georgian_clock_building, gatehouse,
       shopfront_a, shopfront_b, shopfront_c, parish_church, lychgate]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    lines = []
    for fn in ALL:
        if want and fn.__name__ not in want:
            continue
        try:
            reset()
            info = fn()
            ob = bpy.data.objects.get(fn.__name__)
            if ob is not None and len(ob.data.vertices):
                xs = [v.co.x for v in ob.data.vertices]
                ys = [v.co.y for v in ob.data.vertices]
                zs = [v.co.z for v in ob.data.vertices]
                # in game axes: x, z = -Blender y, height = Blender z
                info += "; game bbox x %.2f..%.2f, z %.2f..%.2f, y %.2f..%.2f" % (
                    min(xs), max(xs), -max(ys), -min(ys), min(zs), max(zs))
            lines.append(info)
        except Exception:
            lines.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
        with open(LOG, "w") as f:
            f.write("\n".join(lines) + "\n")
    with open(LOG, "a") as f:
        f.write("DONE\n")
