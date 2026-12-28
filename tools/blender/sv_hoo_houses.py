# House types of Knights Road, Hoo St Werburgh, near and far, and the porches, garages and extensions that vary them.
# Run: blender-launcher.exe --background --python <abs>/sv_hoo_houses.py  -> assets/models/sv_hoo_houses.glb + sv_hoo_houses.log
# Axes: Blender x = game x, -y = game +z (the street front, at y = 0; the house lies behind it at y > 0), z = height.
# x < 0 is the half on the left when seen from the street. One mesh per type; colours come per instance from
# shaders/sv_hoo_house.gdshader. UV.x carries the part (paint) or the window number (glass), UV.y nothing.
# Material names are game keys: ch_brick_old, ch_tile, glass; tint_hung and tint_paint are drawn by that shader too.
import bpy, math, os, random, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "models", "sv_hoo_houses.glb")
LOG = os.path.join(HERE, "sv_hoo_houses.log")
BRICK, ROOF, HUNG, GLASS, PAINT = "ch_brick_old", "ch_tile", "tint_hung", "glass", "tint_paint"
FRAME, DOOR, WHITE, DARK, CONC, POT, GDOOR, BOARD, FELT, PANEL, STONE = range(11)
# fixed colours of the shop parade: 11 yellow 12 pale grey 13 blue 14 orange 15 near black 16 red 17 brown shutter 18 dark shutter 19 painted panel 20 yellowed panel
log = []


class M:
    def __init__(s, name):
        s.name, s.f, s.wid = name, [], 0

    def poly(s, mat, pts, out, part=0):
        a, b, c = pts[0], pts[1], pts[2]
        # Newell normal, so any flat outline works
        n = [0.0, 0.0, 0.0]
        for i in range(len(pts)):
            p, q = pts[i], pts[(i + 1) % len(pts)]
            n[0] += (p[1] - q[1]) * (p[2] + q[2]); n[1] += (p[2] - q[2]) * (p[0] + q[0]); n[2] += (p[0] - q[0]) * (p[1] + q[1])
        if sum(n[i] * out[i] for i in range(3)) < 0:
            pts = list(reversed(pts))
        s.f.append((mat, pts, part))

    def box(s, mat, x0, x1, y0, y1, z0, z1, part=0, skip=""):
        P = lambda x, y, z: (x, y, z)
        if "f" not in skip: s.poly(mat, [P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1)], (0, -1, 0), part)
        if "b" not in skip: s.poly(mat, [P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)], (0, 1, 0), part)
        if "l" not in skip: s.poly(mat, [P(x0, y0, z0), P(x0, y1, z0), P(x0, y1, z1), P(x0, y0, z1)], (-1, 0, 0), part)
        if "r" not in skip: s.poly(mat, [P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1)], (1, 0, 0), part)
        if "t" not in skip: s.poly(mat, [P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)], (0, 0, 1), part)
        if "u" not in skip: s.poly(mat, [P(x0, y0, z0), P(x1, y0, z0), P(x1, y1, z0), P(x0, y1, z0)], (0, 0, -1), part)


FAR = False     # building the far version: windows are flat, small parts left out


def face(side, at):
    """Maps (u along the wall, d outward, z) to x, y for a wall on that side standing at `at`."""
    return {"f": lambda u, d: (u, at - d), "b": lambda u, d: (u, at + d), "l": lambda u, d: (at - d, u), "r": lambda u, d: (at + d, u)}[side]


def obox(m, mat, F, u0, u1, d0, d1, z0, z1, part=0, skip="n"):
    (xa, ya), (xb, yb) = F(u0, d0), F(u1, d1)
    s = {"f": "b", "b": "f", "l": "r", "r": "l"}
    side = "f" if F(0, 1)[1] < F(0, 0)[1] else "b" if F(0, 1)[1] > F(0, 0)[1] else "l" if F(0, 1)[0] < F(0, 0)[0] else "r"
    sk = s[side] if "n" in skip else ""
    m.box(mat, min(xa, xb), max(xa, xb), min(ya, yb), max(ya, yb), z0, z1, part, sk + skip.replace("n", ""))


def window(m, cu, z0, w, h, lights=2, side="f", at=0.0, top=0.0, sill=True, part=FRAME):
    """White casement: `lights` side by side, a transom `top` below the head on alternate lights if top > 0."""
    F = face(side, at)
    N = {"f": (0, -1, 0), "b": (0, 1, 0), "l": (-1, 0, 0), "r": (1, 0, 0)}[side]
    m.wid += 1
    u0, u1 = cu - w / 2, cu + w / 2
    def quad(mat, a, b, za, zb, d, p):
        (xa, ya), (xb, yb) = F(a, d), F(b, d)
        m.poly(mat, [(xa, ya, za), (xb, yb, za), (xb, yb, zb), (xa, ya, zb)], N, p)
    if FAR:
        quad(PAINT, u0, u1, z0, z0 + h, 0.03, part)
        quad(GLASS, u0 + 0.12, u1 - 0.12, z0 + 0.12, z0 + h - 0.12, 0.06, m.wid)
        return
    quad(GLASS, u0, u1, z0, z0 + h, 0.012, m.wid)
    t = 0.075
    for a, b in ((u0, u0 + t), (u1 - t, u1)):
        obox(m, PAINT, F, a, b, 0, 0.055, z0, z0 + h, part, "ntu")
    obox(m, PAINT, F, u0, u1, 0, 0.056, z0, z0 + t, part, "nlr" if side in "fb" else "nfb")
    obox(m, PAINT, F, u0, u1, 0, 0.056, z0 + h - t, z0 + h, part, "nlr" if side in "fb" else "nfb")
    for i in range(1, lights):
        c = u0 + w * i / lights
        obox(m, PAINT, F, c - 0.045, c + 0.045, 0, 0.05, z0 + t, z0 + h - t, part, "ntu")
    if top > 0:
        for i in range(0, lights, 2):
            a, b = u0 + w * i / lights, u0 + w * (i + 1) / lights
            quad(PAINT, a, b, z0 + h - top, z0 + h - top + 0.06, 0.045, part)
    if sill:
        obox(m, PAINT, F, u0 - 0.06, u1 + 0.06, 0, 0.1, z0 - 0.06, z0, CONC)


def door(m, cu, w=0.92, h=2.03, side="f", at=0.0, z=0.12, glazed=0.0, part=DOOR):
    F = face(side, at)
    N = {"f": (0, -1, 0), "b": (0, 1, 0), "l": (-1, 0, 0), "r": (1, 0, 0)}[side]
    def quad(mat, a, b, za, zb, d, p):
        (xa, ya), (xb, yb) = F(a, d), F(b, d)
        m.poly(mat, [(xa, ya, za), (xb, yb, za), (xb, yb, zb), (xa, ya, zb)], N, p)
    if FAR:
        quad(PAINT, cu - w / 2, cu + w / 2, 0, z + h, 0.03, part)
        return
    quad(PAINT, cu - w / 2, cu + w / 2, z, z + h, 0.02, part)
    for s in (-1, 1):
        c = cu + s * (w / 2 + 0.03)
        obox(m, PAINT, F, c - 0.04, c + 0.04, 0, 0.05, z, z + h, FRAME, "nu")
    obox(m, PAINT, F, cu - w / 2 - 0.07, cu + w / 2 + 0.07, 0, 0.055, z + h, z + h + 0.07, FRAME)
    m.wid += 1
    if glazed:
        quad(GLASS, cu - w * 0.32, cu + w * 0.32, z + h * (1 - glazed), z + h - 0.16, 0.03, m.wid)
    else:
        quad(GLASS, cu - w * 0.25, cu + w * 0.25, z + h * 0.66, z + h * 0.88, 0.03, m.wid)
        quad(PAINT, cu + w * 0.33, cu + w * 0.38, z + 0.95, z + 1.12, 0.05, CONC)
    # no step here: lm_sv_hoo_knights.gd lays as many as the ground in front of each door needs


def chimney(m, x, y, z0, z1, w=0.86, d=0.55, pots=2):
    m.box(BRICK, x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0, z1, 0, "u")
    if FAR:
        return
    m.box(BRICK, x - w / 2 - 0.05, x + w / 2 + 0.05, y - d / 2 - 0.05, y + d / 2 + 0.05, z1 - 0.22, z1 - 0.08, 0)
    m.box(PAINT, x - w / 2 + 0.03, x + w / 2 - 0.03, y - d / 2 + 0.03, y + d / 2 - 0.03, z1, z1 + 0.05, CONC, "u")
    for i in range(pots):
        px = x + (i - (pots - 1) / 2) * 0.36
        r, k = 0.1, 6
        ring = [(px + r * math.cos(math.tau * j / k), y + r * math.sin(math.tau * j / k)) for j in range(k)]
        for j in range(k):
            a, b = ring[j], ring[(j + 1) % k]
            m.poly(PAINT, [(a[0], a[1], z1 + 0.04), (b[0], b[1], z1 + 0.04), (b[0], b[1], z1 + 0.2), (a[0], a[1], z1 + 0.2)],
                   ((a[0] + b[0]) / 2 - px, (a[1] + b[1]) / 2 - y, 0), POT)
        m.poly(PAINT, [(a[0], a[1], z1 + 0.18) for a in ring], (0, 0, 1), DARK)


def gutter(m, x0, x1, y, z, side="f"):
    if not FAR:
        d = -1 if side == "f" else 1
        m.box(PAINT, x0, x1, min(y, y + d * 0.1), max(y, y + d * 0.1), z - 0.13, z, WHITE, "b" if d < 0 else "f")
        

def pipe(m, x, y, z0, z1, part=WHITE):
    if not FAR:
        m.box(PAINT, x - 0.04, x + 0.04, y - 0.09, y, z0, z1, part, "btu")


def gable_roof(m, x0, x1, y0, y1, ze, zr, over=0.28, verge=0.1, mat=ROOF, part=0, t=0.13, fascia=True, ym=None):
    """Pitched roof, ridge along x. `ym`: ridge line, if not in the middle."""
    ym = (y0 + y1) / 2 if ym is None else ym
    kf, kb = (zr - ze) / (ym - y0), (zr - ze) / (y1 - ym)
    a, b = x0 - verge, x1 + verge
    p, q = y0 - over, y1 + over
    zf, zb = ze - over * kf, ze - over * kb
    m.poly(mat, [(a, p, zf + t), (b, p, zf + t), (b, ym, zr + t), (a, ym, zr + t)], (0, -1, 1), part)
    m.poly(mat, [(a, q, zb + t), (b, q, zb + t), (b, ym, zr + t), (a, ym, zr + t)], (0, 1, 1), part)
    if FAR:
        return
    m.poly(PAINT, [(a, p, zf), (b, p, zf), (b, ym, zr), (a, ym, zr)], (0, 1, -1), DARK)
    m.poly(PAINT, [(a, q, zb), (b, q, zb), (b, ym, zr), (a, ym, zr)], (0, -1, -1), DARK)
    for x, o in ((a, -1), (b, 1)):
        m.poly(PAINT, [(x, p, zf), (x, p, zf + t), (x, ym, zr + t), (x, ym, zr)], (o, 0, 0), CONC)
        m.poly(PAINT, [(x, q, zb), (x, q, zb + t), (x, ym, zr + t), (x, ym, zr)], (o, 0, 0), CONC)
    m.box(mat, a, b, ym - 0.12, ym + 0.12, zr + t - 0.08, zr + t + 0.045, part, "u")      # ridge tiles
    if fascia:
        m.poly(PAINT, [(a, p, zf), (b, p, zf), (b, p, zf + t), (a, p, zf + t)], (0, -1, 0), WHITE)
        m.poly(PAINT, [(a, q, zb), (b, q, zb), (b, q, zb + t), (a, q, zb + t)], (0, 1, 0), WHITE)
        gutter(m, a, b, p, zf + t)
        gutter(m, a, b, q, zb + t, "b")


def gable_wall(m, x, y0, y1, ze, zr, out, mat=BRICK, part=0, ym=None):
    ym = (y0 + y1) / 2 if ym is None else ym
    m.poly(mat, [(x, y0, ze), (x, y1, ze), (x, ym, zr)], (out, 0, 0), part)


def front_gable(m, cx, w, yf, yb, ze, rise, over=0.25, mat=ROOF, wall=BRICK, wpart=0, t=0.12, back=False, white=True):
    """Roof with its gable to the street: ridge along y from yf back to yb, wall triangle at yf."""
    k = rise / (w / 2)
    e = w / 2 + over
    za, zt = ze - over * k, ze + rise
    y0 = yf - 0.12
    for s in (-1, 1):
        m.poly(mat, [(cx + s * e, y0, za + t), (cx, y0, zt + t), (cx, yb, zt + t), (cx + s * e, yb, za + t)], (s, 0, 1), 0)
        if not FAR:
            m.poly(PAINT, [(cx + s * e, y0, za), (cx, y0, zt), (cx, yf + 0.1, zt), (cx + s * e, yf + 0.1, za)], (0, 0, -1), DARK)
            m.poly(PAINT, [(cx + s * e, y0, za + (0.02 if white else 0)), (cx, y0, zt + (0.02 if white else 0)), (cx, y0, zt + t), (cx + s * e, y0, za + t)], (0, -1, 0), WHITE if white else CONC)
            m.poly(PAINT, [(cx + s * e, y0, za), (cx + s * e, yb, za), (cx + s * e, yb, za + t), (cx + s * e, y0, za + t)], (s, 0, 0), WHITE)
            if back:
                m.poly(PAINT, [(cx + s * e, yb, za), (cx, yb, zt), (cx, yb, zt + t), (cx + s * e, yb, za + t)], (0, 1, 0), CONC)
    m.poly(wall, [(cx - w / 2, yf, ze), (cx + w / 2, yf, ze), (cx, yf, zt)], (0, -1, 0), wpart)
    if back:
        m.poly(wall, [(cx - w / 2, yb - 0.1, ze), (cx + w / 2, yb - 0.1, ze), (cx, yb - 0.1, zt)], (0, 1, 0), wpart)


def ring_faces(m, mat, a, b, part=0, rise=0.3):
    """Joins two rectangles (x0, x1, y0, y1, z): a below, b above."""
    A = [(a[0], a[2], a[4]), (a[1], a[2], a[4]), (a[1], a[3], a[4]), (a[0], a[3], a[4])]
    B = [(b[0], b[2], b[4]), (b[1], b[2], b[4]), (b[1], b[3], b[4]), (b[0], b[3], b[4])]
    for i, o in enumerate(((0, -1, rise), (1, 0, rise), (0, 1, rise), (-1, 0, rise))):
        j = (i + 1) % 4
        m.poly(mat, [A[i], A[j], B[j], B[i]], o, part)


def hip(m, x0, x1, y0, y1, ze, zr, over=0.25, hipin=None, mat=ROOF, t=0.1, white=True):
    """Hipped roof; `hipin`: how far in the ridge ends lie."""
    ym = (y0 + y1) / 2
    k = (zr - ze) / (ym - y0)
    hi = (ym - y0) if hipin is None else hipin
    kx = (zr - ze) / hi
    a, b, p, q = x0 - over, x1 + over, y0 - over, y1 + over
    z = ze - over * k
    r0, r1 = (x0 + hi, ym, zr + t), (x1 - hi, ym, zr + t)
    z += t
    m.poly(mat, [(a, p, z), (b, p, z), r1, r0], (0, -1, 1))
    m.poly(mat, [(a, q, z), (b, q, z), r1, r0], (0, 1, 1))
    m.poly(mat, [(a, p, z), (a, q, z), r0], (-1, 0, 1))
    m.poly(mat, [(b, p, z), (b, q, z), r1], (1, 0, 1))
    if not FAR:
        ring_faces(m, PAINT, (a, b, p, q, z - 0.13), (a, b, p, q, z), WHITE if white else DARK, 0)
        m.poly(PAINT, [(a, p, z - 0.12), (b, p, z - 0.12), (b, q, z - 0.12), (a, q, z - 0.12)], (0, 0, -1), DARK)
        # hip and ridge tiles
        for c, r in (((a, p, z), r0), ((a, q, z), r0), ((b, p, z), r1), ((b, q, z), r1), (r0, r1)):
            strip(m, mat, c, r)


def strip(m, mat, c, r, w=0.11, up=0.05):
    dx, dy = r[0] - c[0], r[1] - c[1]
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L * w, dx / L * w
    top0, top1 = (c[0], c[1], c[2] + up), (r[0], r[1], r[2] + up)
    m.poly(mat, [(c[0] + nx, c[1] + ny, c[2] - 0.02), (r[0] + nx, r[1] + ny, r[2] - 0.02), top1, top0], (nx, ny, 0.05))
    m.poly(mat, [(c[0] - nx, c[1] - ny, c[2] - 0.02), (r[0] - nx, r[1] - ny, r[2] - 0.02), top1, top0], (-nx, -ny, 0.05))


def lean(m, x0, x1, y_wall, depth, z_top, drop, mat=ROOF, t=0.1, sides=True):
    """Single slope against the wall at y_wall, coming forward `depth`."""
    y = y_wall - depth
    m.poly(mat, [(x0, y, z_top - drop + t), (x1, y, z_top - drop + t), (x1, y_wall, z_top + t), (x0, y_wall, z_top + t)], (0, -1, 1))
    if FAR:
        return
    m.poly(PAINT, [(x0, y, z_top - drop), (x1, y, z_top - drop), (x1, y_wall, z_top), (x0, y_wall, z_top)], (0, 0, -1), WHITE)
    m.poly(PAINT, [(x0, y, z_top - drop - 0.05), (x1, y, z_top - drop - 0.05), (x1, y, z_top - drop + t), (x0, y, z_top - drop + t)], (0, -1, 0), WHITE)
    for x, o in ((x0, -1), (x1, 1)):
        m.poly(PAINT, [(x, y, z_top - drop), (x, y, z_top - drop + t), (x, y_wall, z_top + t), (x, y_wall, z_top)], (o, 0, 0), WHITE)


def walls(m, x0, x1, y0, y1, z1, mat=BRICK, skip="tu", z0=-1.5, part=0):
    m.box(mat, x0, x1, y0, y1, z0, z1, part, skip)


# ---------------------------------------------------------------- the types
def type_d(m, W=13.6, n=2, D=7.6, quad=False):
    """Tile-hung pair (n = 2) or row: brick below, ribbed tiles leaning in above, shallow hip. quad: two windows a home on each floor."""
    h = W / 2
    walls(m, -h, h, 0, D, 2.62)
    lip, brk, eav = 2.55, 2.86, 4.95
    R = lambda o, z: (-h - o, h + o, -o, D + o, z)
    if not FAR:
        ring_faces(m, PAINT, R(0.0, lip), R(0.15, lip), WHITE, -5)
        ring_faces(m, PAINT, R(0.15, lip - 0.03), R(0.155, lip + 0.05), WHITE, 0)
    ring_faces(m, HUNG, R(0.155, lip + 0.05), R(0.03, brk))
    ring_faces(m, HUNG, R(0.03, brk), R(-0.5, eav))
    hip(m, -h + 0.5, h - 0.5, 0.5, D - 0.5, eav, 6.8, 0.13, white=False, t=0.08)
    u = W / n
    for i in range(n):
        x0 = -h + u * i
        s = 1 if i * 2 < n else -1                # doors toward the nearer end of the row
        x = lambda f: x0 + (f if s > 0 else u - f)
        for back in (False, True):
            w = 2.75 if not back else 1.9
            c = x(u * 0.56)
            sd, at = ("b", D) if back else ("f", 0.0)
            F = face(sd, at)
            for c, w, l in ((x(2.6), 1.75, 2), (x(5.55), 1.75, 2)) if quad and not back else ((c, w, 3 if back else 4),):
                if not FAR:
                    obox(m, PAINT, F, c - w / 2 - 0.05, c + w / 2 + 0.05, -0.5, 0.03, 3.42, 4.8, WHITE, "nu")
                window(m, c, 3.47, w, 1.26, l, sd, at - 0.03 if not back else at + 0.03, 0.38, sill=False)
            for c, w in ((x(2.75), 1.45), (x(5.45), 1.6)) if quad and not back else ((x(u * 0.62), 1.5 if back else 1.85),):
                window(m, c, 0.92, w, 1.28, 3 if w > 1.8 else 2, sd, at, 0.36)
            door(m, x(1.05) if not back else x(1.9), side=sd, at=at, glazed=0.0 if not back else 0.6)
        pipe(m, x(0.22), 0, 0, 2.5, DARK)
    for s, at in (("l", -h), ("r", h)):
        F = face(s, at)
        if not FAR:
            obox(m, PAINT, F, 2.95, 4.75, -0.5, 0.0, 3.55, 4.72, WHITE, "nu")
        window(m, 3.85, 3.6, 1.7, 1.08, 2, s, at, sill=False)
    k = (6.8 - eav) / (D / 2 - 0.5)
    for i in range(n):
        x = -h + u * (i + 0.5)
        x = x * (0.62 if n == 2 else 0.88)      # near the party walls
        chimney(m, x, D / 2 + 0.25, 6.3, 7.62, 0.8, 0.5)


def type_a(m, W=13.4, D=8.0):
    h = W / 2
    ze, zr = 4.95, 7.6
    walls(m, -h, h, 0, D, ze)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, ze, zr, s)
    gable_roof(m, -h, h, 0, D, ze, zr)
    for s in (-1, 1):
        window(m, s * (h - 1.75), 3.52, 1.8, 1.15, 3, top=0.35)
        window(m, s * 1.85, 3.52, 1.05, 1.15, 2)
        window(m, s * (h - 2.05), 0.9, 2.1, 1.3, 3, top=0.38)
        window(m, s * 1.95, 1.25, 0.7, 0.95, 1)
        door(m, s * 0.72, glazed=0.55)
        window(m, s * (h - 1.9), 3.52, 1.7, 1.1, 3, "b", D)
        window(m, s * 1.7, 3.62, 0.8, 1.0, 1, "b", D)
        window(m, s * (h - 2.3), 0.95, 1.8, 1.2, 3, "b", D)
        door(m, s * 1.6, side="b", at=D, glazed=0.6)
        pipe(m, s * 3.05, 0, 0, 4.7)


def type_b(m, W=12.8, D=8.5):
    """Pair with one projecting gable, right of the middle."""
    h, yr = W / 2, 0.95
    ze, zr = 4.95, 7.6
    g0, g1 = -0.05, 4.45
    walls(m, -h, h, yr, D, ze)
    walls(m, g0, g1, 0, yr, ze, skip="tub")
    for s in (-1, 1):
        gable_wall(m, s * h, yr, D, ze, zr, s)
    gable_roof(m, -h, h, yr, D, ze, zr)
    front_gable(m, (g0 + g1) / 2, g1 - g0, 0, yr + 2.6, ze, 1.7)
    window(m, -4.7, 3.52, 1.8, 1.15, 3, at=yr, top=0.35)
    window(m, -1.75, 3.52, 1.05, 1.15, 2, at=yr)
    window(m, -4.55, 0.9, 2.1, 1.3, 3, at=yr, top=0.38)
    door(m, -1.05, at=yr, glazed=0.55)
    window(m, 2.2, 3.5, 1.6, 1.15, 3, top=0.35)
    window(m, 2.2, 0.9, 1.9, 1.3, 3, top=0.38)
    window(m, 5.45, 0.95, 0.95, 1.25, 1, at=yr)        # the second home is entered from the end
    door(m, 3.4, side="r", at=h, glazed=0.5)
    for x in (-4.4, 4.2):
        window(m, x, 3.52, 1.7, 1.1, 3, "b", D)
        window(m, x, 0.95, 1.8, 1.2, 3, "b", D)
    door(m, -1.2, side="b", at=D, glazed=0.6); door(m, 1.2, side="b", at=D, glazed=0.6)
    window(m, 4.6, 3.6, 0.8, 1.0, 1, "l", -h); window(m, 4.6, 3.6, 0.8, 1.0, 1, "r", h)
    pipe(m, -0.18, yr, 0, 4.7)
    pipe(m, -3.2, yr, 0, 4.7)


def type_b2(m, W=18.4, D=8.9):
    """Row with two projecting gables, one at the left end, one left of the middle."""
    h, yr = W / 2, 0.95
    ze, zr = 4.95, 7.5
    walls(m, -h, h, yr, D, ze)
    gs = ((-h, -h + 4.7), (-2.75, 1.95))
    for g0, g1 in gs:
        walls(m, g0, g1, 0, yr, ze, skip="tub")
        front_gable(m, (g0 + g1) / 2, g1 - g0, 0, yr + 2.8, ze, 1.75)
        c = (g0 + g1) / 2
        window(m, c, 3.5, 1.7, 1.15, 3, top=0.35)
        window(m, c, 0.9, 2.1, 1.3, 3, top=0.38)
    for s in (-1, 1):
        gable_wall(m, s * h, yr, D, ze, zr, s)
    gable_roof(m, -h, h, yr, D, ze, zr)
    door(m, -3.65, at=yr, glazed=0.5)
    window(m, -3.6, 3.6, 0.95, 1.05, 2, at=yr)
    for x, w in ((3.4, 1.05), (6.4, 1.9)):
        window(m, x, 3.52, w, 1.15, 2 if w < 1.5 else 3, at=yr, top=0.0 if w < 1.5 else 0.35)
    window(m, 7.1, 0.9, 2.1, 1.3, 3, at=yr, top=0.38)
    door(m, 3.15, at=yr, glazed=0.5)
    window(m, 4.75, 1.2, 0.9, 1.0, 1, at=yr)
    for x in (-6.6, -2.2, 2.2, 6.6):
        window(m, x, 3.52, 1.7, 1.1, 3, "b", D)
        window(m, x, 0.95, 1.8, 1.2, 3, "b", D)
    pipe(m, 2.15, yr, 0, 4.7)


def type_c(m, W=20.0, D=7.0):
    """Long low hipped pair; the end slopes of the roof run on down to single-storey ends."""
    h, a = W / 2, W / 2 - 2.35
    ze, zr, zl = 4.95, 7.1, 2.55
    walls(m, -a, a, 0, D, ze)
    ym = D / 2
    o = 0.25
    kf = (zr - ze) / ym
    kx = (ze - zl) / (h - a)
    rx = a - (zr - ze) / kx
    t = 0.1
    zf = ze - o * kf + t
    # front and back slopes
    xe = a + o * kf / kx           # where the end slope passes eaves height
    m.poly(ROOF, [(-xe, -o, zf), (xe, -o, zf), (rx, ym, zr + t), (-rx, ym, zr + t)], (0, -1, 1))
    m.poly(ROOF, [(-xe, D + o, zf), (xe, D + o, zf), (rx, ym, zr + t), (-rx, ym, zr + t)], (0, 1, 1))
    xl, zz = h + 0.2, zl - 0.2 * kx + t
    for s in (-1, 1):
        m.poly(ROOF, [(s * xe, -o, zf), (s * rx, ym, zr + t), (s * xe, D + o, zf)], (s, 0, 1))
        m.poly(ROOF, [(s * xe, -o, zf), (s * xe, D + o, zf), (s * xl, D + o, zz), (s * xl, -o, zz)], (s, 0, 1))
        for y, out in ((0, -1), (D, 1)):
            m.poly(BRICK, [(s * a, y, -1.5), (s * h, y, -1.5), (s * h, y, zl), (s * a, y, ze)], (0, out, 0))
        m.poly(BRICK, [(s * h, 0, -1.5), (s * h, D, -1.5), (s * h, D, zl), (s * h, 0, zl)], (s, 0, 0))
        if not FAR:
            for y, out in ((-o, -1), (D + o, 1)):
                m.poly(PAINT, [(s * xe, y, zf - 0.14), (s * xl, y, zz - 0.14), (s * xl, y, zz), (s * xe, y, zf)], (0, out, 0), DARK)
            m.poly(PAINT, [(s * xl, -o, zz - 0.14), (s * xl, D + o, zz - 0.14), (s * xl, D + o, zz), (s * xl, -o, zz)], (s, 0, 0), WHITE)
            m.poly(PAINT, [(s * xe, -o, zf - 0.13), (s * xl, -o, zz - 0.13), (s * xl, 0.1, zz - 0.13), (s * xe, 0.1, zf - 0.13)], (0, 0, -1), DARK)
            strip(m, ROOF, (s * xe, -o, zf), (s * rx, ym, zr + t)); strip(m, ROOF, (s * xe, D + o, zf), (s * rx, ym, zr + t))
        window(m, s * (h - 1.05), 1.15, 0.95, 0.95, 2)
        window(m, 3.5, 1.2, 0.8, 0.9, 1, "l" if s < 0 else "r", s * h)
        pipe(m, s * (a - 0.15), 0, 0, 4.7)
    if not FAR:
        m.poly(PAINT, [(-xe, -o, zf - 0.13), (xe, -o, zf - 0.13), (xe, 0.1, zf - 0.13), (-xe, 0.1, zf - 0.13)], (0, 0, -1), DARK)
        gutter(m, -xe, xe, -o + 0.02, zf + 0.01)
        gutter(m, -xe, xe, D + o - 0.02, zf + 0.01, "b")
        strip(m, ROOF, (-rx, ym, zr + t), (rx, ym, zr + t))
    for f in (-0.8, -0.6, -0.17, 0.1, 0.45, 0.65):
        window(m, a * f, 3.5, 1.08, 1.12, 2)
    for x, w in ((-5.2, 1.7), (2.2, 1.5), (5.0, 1.7)):
        window(m, x, 0.92, w, 1.25, 3 if w > 1.6 else 2, top=0.36)
    window(m, -2.6, 1.25, 0.65, 0.9, 1)
    door(m, -1.35, glazed=0.75); door(m, 0.35, glazed=0.75)
    for x in (-5.5, -2.0, 2.0, 5.5):
        window(m, x, 3.5, 1.5, 1.1, 2, "b", D); window(m, x, 0.95, 1.7, 1.2, 3, "b", D)


def type_e(m, W=12.2, D=7.8):
    """Hipped pair, doors at the outer ends, one chimney in the middle."""
    h = W / 2
    walls(m, -h, h, 0, D, 4.95)
    hip(m, -h, h, 0, D, 4.95, 7.0, 0.32)
    for s in (-1, 1):
        window(m, s * (h - 0.95), 3.55, 0.75, 1.1, 1)
        window(m, s * 2.25, 3.52, 2.1, 1.15, 3, top=0.35)
        window(m, s * 2.25, 0.9, 1.9, 1.3, 3, top=0.38)
        door(m, s * (h - 1.0), glazed=0.0)
        window(m, s * 2.4, 3.52, 1.7, 1.1, 3, "b", D); window(m, s * 2.4, 0.95, 1.8, 1.2, 3, "b", D)
        door(m, s * (h - 1.2), side="b", at=D, glazed=0.6)
        window(m, 4.6, 3.6, 0.8, 1.0, 1, "l" if s < 0 else "r", s * h)
        pipe(m, s * (h - 0.15), 0, 0, 4.7)
    chimney(m, 0, D / 2, 6.6, 8.1, 1.15, 0.75, 4)


def type_f(m, W=27.2, D=8.8):
    """Terrace of four: a projecting gable near each end, tiled hoods in the angles."""
    h, yr = W / 2, 0.9
    ze, zr = 4.95, 7.35
    walls(m, -h, h, yr, D, ze)
    for s in (-1, 1):
        gable_wall(m, s * h, yr, D, ze, zr, s)
        g0, g1 = sorted((s * (h - 3.0), s * (h - 7.6)))
        c = (g0 + g1) / 2
        walls(m, g0, g1, 0, yr, ze, skip="tub")
        front_gable(m, c, g1 - g0, 0, yr + 2.8, ze, 1.75)
        window(m, c, 3.5, 1.7, 1.15, 3, top=0.35)
        window(m, c, 0.9, 2.1, 1.3, 3, top=0.38)
        window(m, s * (h - 1.4), 0.95, 0.9, 1.2, 1, at=yr)
        door(m, s * (h - 8.35), at=yr, glazed=0.4)
        lean(m, min(s * (h - 7.6), s * (h - 9.5)), max(s * (h - 7.6), s * (h - 9.5)), yr, 0.95, 2.95, 0.55)
        window(m, s * (h - 8.6), 3.55, 0.95, 1.08, 2, at=yr)
        window(m, s * 1.9, 3.52, 1.7, 1.12, 3, at=yr, top=0.35)
        window(m, s * 2.35, 0.9, 1.95, 1.3, 3, at=yr, top=0.38)
        door(m, s * 0.75, at=yr, glazed=0.4)
        window(m, 4.4, 3.6, 0.8, 1.0, 1, "l" if s < 0 else "r", s * h)
        pipe(m, s * (h - 10.0), yr, 0, 4.7)
        for x in (2.4, 5.6, 9.0, 11.8):
            window(m, s * x, 3.52, 1.5, 1.1, 2, "b", D); window(m, s * x, 0.95, 1.6, 1.2, 2, "b", D)
    gable_roof(m, -h, h, yr, D, ze, zr)


def type_h(m, W=15.4, D=8.4):
    """Pair with a projecting gable at each end; between them two upper windows that break the eaves and one tiled hood over both doors."""
    h, yr = W / 2, 0.95
    ze, zr = 4.95, 7.3
    walls(m, -h, h, yr, D, ze)
    for s in (-1, 1):
        gable_wall(m, s * h, yr, D, ze, zr, s)
        g0, g1 = sorted((s * h, s * (h - 4.5)))
        c = (g0 + g1) / 2
        walls(m, g0, g1, 0, yr, ze, skip="tub")
        front_gable(m, c, g1 - g0, 0, yr + 2.8, ze, 1.75)
        window(m, c, 3.5, 1.7, 1.15, 3, top=0.35)
        window(m, c, 0.9, 2.0, 1.3, 3, top=0.38)
        door(m, s * 2.45, at=yr, glazed=0.4)
        window(m, s * 1.05, 0.95, 1.4, 1.25, 2, at=yr, top=0.38)
        window(m, s * 1.55, 3.7, 1.25, 1.15, 2, at=yr)
        front_gable(m, s * 1.55, 1.7, yr, yr + 1.4, ze, 0.45, 0.12, wall=PAINT, wpart=WHITE)
        window(m, 4.4, 3.6, 0.8, 1.0, 1, "l" if s < 0 else "r", s * h)
        window(m, 3.2, 0.95, 0.8, 1.2, 1, "l" if s < 0 else "r", s * h)
        for x in (1.9, 5.6):
            window(m, s * x, 3.52, 1.5, 1.1, 2, "b", D); window(m, s * x, 0.95, 1.6, 1.2, 2, "b", D)
        pipe(m, s * 3.1, yr, 0, 4.7)
    lean(m, -3.2, 3.2, yr, 0.95, 2.95, 0.55)
    gable_roof(m, -h, h, yr, D, ze, zr)


def bow(m, cx, y, z0, w, h, d=0.5, segs=5):
    """Shallow curved bay window with a white base and flat head."""
    pts = []
    for i in range(segs + 1):
        a = -1 + 2 * i / segs
        pts.append((cx + a * w / 2, y - d * (1 - a * a) - 0.02))
    m.wid += 1
    for i in range(segs):
        a, b = pts[i], pts[i + 1]
        o = ((a[0] + b[0]) / 2 - cx, -1.2, 0)
        q = lambda za, zb, k: [(a[0] * (1 - k) + b[0] * k, a[1] * (1 - k) + b[1] * k, za), (b[0] * (1 - k) + a[0] * k, b[1] * (1 - k) + a[1] * k, za),
                               (b[0] * (1 - k) + a[0] * k, b[1] * (1 - k) + a[1] * k, zb), (a[0] * (1 - k) + b[0] * k, a[1] * (1 - k) + b[1] * k, zb)]
        m.poly(PAINT, q(z0 - 0.12, z0 + h + 0.1, 0), o, FRAME)
        for za, zb in ((z0 + 0.06, z0 + h * 0.64), (z0 + h * 0.7, z0 + h - 0.06)):
            g = [(p[0] + 0.0, p[1] - 0.012, p[2]) for p in q(za, zb, 0.09)]
            m.poly(GLASS, g, o, m.wid)
    if not FAR:
        m.poly(PAINT, [(p[0], p[1], z0 + h + 0.1) for p in pts], (0, 0, 1), WHITE)
        m.poly(PAINT, [(p[0], p[1], z0 - 0.12) for p in pts], (0, 0, -1), WHITE)


def type_g(m, W=11.0, D=8.4):
    """1970s block: very low roof, brick bay with a bow window at the left, panels and a gabled porch at the right."""
    h = W / 2
    ze, zr = 5.15, 6.35
    walls(m, -h, h, 0, D, ze)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, ze, zr, s)
    gable_roof(m, -h, h, 0, D, ze, zr, 0.35, 0.12)
    x0 = -h + 3.75
    m.box(HUNG, x0, h + 0.03, -0.05, 0.02, 2.62, ze, 0, "bt")
    window(m, -h + 1.9, 3.5, 2.4, 1.3, 4, top=0.4)
    bow(m, -h + 1.9, 0, 0.75, 2.6, 1.7)
    window(m, x0 + 0.8, 3.6, 1.1, 1.2, 2, at=-0.05)
    window(m, x0 + 3.35, 3.5, 2.4, 1.3, 4, at=-0.05, top=0.4)
    window(m, h - 1.05, 3.6, 1.05, 1.2, 2, at=-0.05)
    window(m, h - 1.5, 0.9, 2.3, 1.3, 4, top=0.4)
    for x in (-3.6, -0.6, 3.4):
        window(m, x, 3.5, 1.8, 1.2, 3, "b", D); window(m, x, 0.95, 1.9, 1.25, 3, "b", D)
    pipe(m, x0 - 0.1, 0, 0, 5.0)


def type_k(m, W=9.6, D=11.4):
    """Bungalow with its gable to the road."""
    h = W / 2
    ze, rise = 2.45, 1.55
    walls(m, -h, h, 0, D, ze)
    front_gable(m, 0, W, 0, D, ze, rise, 0.35, wall=HUNG, back=True)
    m.box(PAINT, -h, h, -0.05, 0, ze - 0.02, ze + 0.1, WHITE, "b")
    window(m, -2.35, 0.75, 2.3, 1.5, 3, top=0.42)
    door(m, 1.55, 0.95, glazed=0.8)
    window(m, 2.55, 0.6, 0.75, 1.65, 1)
    window(m, 3.9, 1.1, 0.8, 1.1, 1)
    for s in (-1, 1):
        sd = "l" if s < 0 else "r"
        window(m, 3.2, 1.0, 1.6, 1.15, 3, sd, s * h); window(m, 7.6, 1.0, 1.4, 1.15, 2, sd, s * h)
        window(m, s * 2.4, 0.95, 1.9, 1.25, 3, "b", D)
    chimney(m, 1.9, 4.6, 2.9, 4.65, 0.8, 0.6, 1)


def type_j(m, W=10.6, D=7.4):
    """Bungalow under one long single slope, low at the front."""
    h = W / 2
    zf, zb = 2.4, 4.1
    k = (zb - zf) / D
    m.poly(BRICK, [(-h, 0, -1.5), (h, 0, -1.5), (h, 0, zf), (-h, 0, zf)], (0, -1, 0))
    m.poly(HUNG, [(-h, D, -1.5), (h, D, -1.5), (h, D, zb), (-h, D, zb)], (0, 1, 0))
    for s in (-1, 1):
        m.poly(BRICK, [(s * h, 0, -1.5), (s * h, D, -1.5), (s * h, D, zb), (s * h, 0, zf)], (s, 0, 0))
    o, t = 0.35, 0.14
    a, b, p, q = -h - 0.15, h + 0.15, -o, D + 0.15
    z0, z1 = zf - o * k, zb + 0.15 * k
    m.poly(ROOF, [(a, p, z0 + t), (b, p, z0 + t), (b, q, z1 + t), (a, q, z1 + t)], (0, 0, 1))
    if not FAR:
        m.poly(PAINT, [(a, p, z0), (b, p, z0), (b, q, z1), (a, q, z1)], (0, 0, -1), WHITE)
        for x, s in ((a, -1), (b, 1)):
            m.poly(PAINT, [(x, p, z0 - 0.05), (x, q, z1 - 0.05), (x, q, z1 + t), (x, p, z0 + t)], (s, 0, 0), WHITE)
        m.poly(PAINT, [(a, p, z0 - 0.05), (b, p, z0 - 0.05), (b, p, z0 + t), (a, p, z0 + t)], (0, -1, 0), WHITE)
        m.poly(PAINT, [(a, q, z1 - 0.05), (b, q, z1 - 0.05), (b, q, z1 + t), (a, q, z1 + t)], (0, 1, 0), WHITE)
    window(m, -2.9, 0.95, 1.9, 1.15, 2); window(m, 0.5, 0.95, 1.45, 1.1, 2); window(m, 2.9, 0.95, 1.45, 1.1, 2)
    door(m, 5.6, side="l", at=-h, glazed=0.6)
    window(m, 5.0, 1.3, 0.8, 0.95, 1, "r", h)
    chimney(m, -1.4, D - 0.5, 3.6, 5.0, 0.6, 0.55, 1)


def type_t(m, W=14.7, D=8.4):
    """Plain brown brick two-storey row."""
    h = W / 2
    walls(m, -h, h, 0, D, 4.95)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, 4.95, 7.0, s)
    gable_roof(m, -h, h, 0, D, 4.95, 7.0, 0.35, 0.15)
    for s in (-1, 1):
        for x, w in ((1.6, 1.1), (3.7, 2.0), (6.2, 1.2)):
            window(m, s * x, 3.52, w, 1.15, 3 if w > 1.5 else 2)
        window(m, s * 4.8, 0.9, 2.2, 1.3, 4, top=0.38)
        window(m, s * 2.6, 1.2, 0.8, 1.0, 1)
        door(m, s * 1.3, glazed=0.5)
        window(m, s * 4.6, 3.52, 1.8, 1.1, 3, "b", D); window(m, s * 4.6, 0.95, 1.9, 1.2, 3, "b", D)
        door(m, s * 1.8, side="b", at=D, glazed=0.6)
        chimney(m, s * 3.6, D / 2, 6.4, 7.75, 0.8, 0.55, 1)


def type_t1(m, W=9.0, D=8.2):
    """Detached version."""
    h = W / 2
    walls(m, -h, h, 0, D, 4.95)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, 4.95, 6.6, s)
        window(m, s * 3.0, 0.9, 1.9, 1.3, 3, top=0.38)
        window(m, s * 3.0, 3.52, 1.5, 1.15, 3)
        window(m, s * 2.6, 3.52, 1.7, 1.1, 3, "b", D); window(m, s * 2.6, 0.95, 1.8, 1.2, 3, "b", D)
    window(m, 0, 3.55, 1.0, 1.1, 2)
    gable_roof(m, -h, h, 0, D, 4.95, 6.6, 0.35, 0.15)
    door(m, 0, glazed=0.5)


def type_tg(m, W=5.5, D=8.8):
    """Detached narrow house, gable to the road, bow window."""
    h = W / 2
    walls(m, -h, h, 0, D, 4.95)
    front_gable(m, 0, W, 0, D, 4.95, 1.75, 0.3, back=True)
    window(m, -1.2, 3.52, 1.6, 1.15, 3, top=0.35); window(m, 1.5, 3.52, 1.1, 1.15, 2)
    bow(m, -1.15, 0, 0.7, 2.3, 1.6, 0.4)
    door(m, 1.6, glazed=0.0)
    m.box(PAINT, 0.95, 2.25, -0.35, 0, 2.3, 2.42, WHITE, "b")
    window(m, 0, 3.52, 1.8, 1.1, 3, "b", D); window(m, 0, 0.95, 2.0, 1.2, 3, "b", D)


def type_k2(m, W=12.1, D=10.1):
    """Bungalow with its ridge along the road: a wide window, a glazed door and a squat stone chimney near the right end."""
    h = W / 2
    walls(m, -h, h, 0, D, 2.45)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, 2.45, 4.1, s)
        window(m, 5.0, 1.0, 1.4, 1.1, 2, "l" if s < 0 else "r", s * h)
        window(m, s * 3.0, 0.95, 1.9, 1.25, 3, "b", D)
    gable_roof(m, -h, h, 0, D, 2.45, 4.1, 0.4, 0.2)
    window(m, -3.0, 1.0, 2.5, 1.15, 3, top=0.36)
    door(m, 2.2, 0.95, glazed=0.8); window(m, 1.3, 0.2, 0.75, 2.0, 1)
    m.box(PAINT, 3.3, 4.9, -0.12, 0.7, -1.2, 4.35, STONE, "u")
    m.box(PAINT, 3.25, 4.95, -0.17, 0.75, 4.35, 4.45, CONC)


def type_v(m, W=9.5, D=8.0):
    """Two houses of the older terrace on Bell's Lane: brown brick, bay below, chimneys on the party walls."""
    h = W / 2
    ze, zr = 5.1, 7.5
    walls(m, -h, h, 0, D, ze)
    for s in (-1, 1):
        gable_wall(m, s * h, 0, D, ze, zr, s)
        window(m, s * 2.4, 3.3, 1.7, 1.35, 2, top=0.4)
        m.box(PAINT, s * 2.9 - 0.95, s * 2.9 + 0.95, -0.6, 0, 0.75, 2.45, WHITE, "ub")
        m.box(BRICK, s * 2.9 - 0.95, s * 2.9 + 0.95, -0.6, 0, -1.4, 0.75, 0, "tub")
        window(m, s * 2.9, 0.85, 1.7, 1.4, 3, at=-0.6, sill=False)
        door(m, s * 0.95, glazed=0.35)
        window(m, s * 2.6, 3.3, 1.2, 1.2, 2, "b", D); window(m, s * 2.6, 0.95, 1.3, 1.2, 2, "b", D)
    gable_roof(m, -h, h, 0, D, ze, zr, 0.3, 0.02)
    lean(m, -h + 0.7, h - 0.7, 0, 0.75, 2.95, 0.4)
    chimney(m, h - 0.45, D / 2, 6.9, 8.6, 0.8, 0.9, 3)

def type_p(m):
    """The shop parade: six bays of 5.75 m, three storeys, and the flat-roofed annex at the right (west) end.
    Mapped front 43.4 m; origin in the middle of it."""
    x0, x1, D, bay = -21.7, 12.8, 7.9, 5.75
    ze, zr = 8.35, 10.0
    # shell
    m.box(PAINT, x0, x1, 0.25, D, -0.6, ze, PANEL, "tulr")
    for x, s in ((x0, -1), (x1, 1)):
        m.poly(PAINT, [(x, 0, -1.5), (x, D, -1.5), (x, D, ze), (x, 0, ze)], (s, 0, 0), STONE)
        m.poly(PAINT, [(x, 0, ze), (x, D, ze), (x, D / 2, zr)], (s, 0, 0), STONE)
        for z in (3.95, 6.6):
            window(m, 4.6, z, 0.9, 1.1, 1, "l" if s < 0 else "r", x)
    gable_roof(m, x0, x1, 0, D, ze, zr, 0.3, 0.05, fascia=False)
    if not FAR:
        m.box(PAINT, x0 - 0.05, x1 + 0.05, -0.32, -0.2, ze - 0.22, ze + 0.0, DARK)
    for i in range(7):                       # rough stone piers between the bays
        x = x0 + bay * i
        a, b = max(x0, x - 0.22), min(x1, x + 0.22)
        m.box(PAINT, a, b, -0.02, 0.3, -0.6, ze, STONE, "tub")
    signs = (11, 12, 13, 14, 15, 16)         # east to west: convenience, hairdresser, chemist, takeaway, funeral director, food and wine
    for i in range(6):
        a, b = x0 + bay * i + 0.22, x0 + bay * (i + 1) - 0.22
        c = (a + b) / 2
        pan = 19 if i == 4 else PANEL
        for f in (0, 1):
            z = 3.2 + 2.58 * f
            # panels with deep horizontal joints
            for j in range(3):
                za = z + 0.05 + j * 0.84
                if FAR:
                    if j == 0:
                        m.poly(PAINT, [(a, 0.1, z), (b, 0.1, z), (b, 0.1, z + 2.58), (a, 0.1, z + 2.58)], (0, -1, 0), pan)
                else:
                    m.box(PAINT, a, b, 0.1, 0.25, za, za + 0.78, pan, "b")
            end = i in (0, 5)
            ws = [(c - 0.0, 2.5, 4)] if not end else [(c + (0.7 if i == 0 else -0.7) * -1, 2.3, 4), (c + (1.7 if i == 0 else -1.7), 0.85, 1)]
            for (wc, w, l) in ws:
                window(m, wc, z + 0.95, w, 1.35, l, at=0.1, top=0.4)
                m.box(PAINT, wc - w / 2, wc + w / 2, 0.03, 0.1, z + 0.2, z + 0.86, 20 if (i + f) % 3 == 0 else 19, "b")
            window(m, c - 1.3, z + 0.9, 1.5, 1.2, 2, "b", D); window(m, c + 1.4, z + 0.9, 1.1, 1.2, 1, "b", D)
        # shop front
        m.box(PAINT, a, b, 0.12, 0.25, 2.55, 3.1, signs[i], "b")
        if i in (3,):
            m.box(PAINT, a, b, 0.12, 0.25, -0.1, 2.5, 17, "b")
        else:
            m.wid += 1
            m.poly(GLASS, [(a, 0.18, 0.45), (b, 0.18, 0.45), (b, 0.18, 2.5), (a, 0.18, 2.5)], (0, -1, 0), 900 + i)
            fr = {0: 13, 1: DARK, 2: WHITE, 4: DARK, 5: 16}[i]
            m.box(PAINT, a, b, 0.1, 0.2, -0.1, 0.45, fr, "b")
            dx = c + (0.2 if i % 2 else -0.4)
            for x in (a, dx - 0.5, dx + 0.5, b - 0.08, (a + dx - 0.5) / 2):
                m.box(PAINT, x, x + 0.08, 0.1, 0.18, 0.4, 2.5, fr, "btu")
            if not FAR:
                m.poly(PAINT, [(dx - 0.42, 0.08, 0.05), (dx + 0.5, 0.08, 0.05), (dx + 0.5, 0.08, 1.0), (dx - 0.42, 0.08, 1.0)], (0, -1, 0), 21 if i == 2 else fr)
    m.box(PAINT, x0, x1 + 8.9, -1.15, 0.05, 3.1, 3.24, DARK, "b")     # thin canopy along the whole front
    m.box(PAINT, x0, x1 + 8.9, -1.12, 0.0, 3.24, 3.27, FELT, "bu")
    for i in range(4):
        chimney(m, x0 + bay * (0.55 + 1.65 * i), D / 2, 9.4, 11.3, 1.25, 0.7, 3)
    # annex: takeaway at the west end, 8.9 m wide and 17.8 m deep
    a, b = x1, 21.7
    m.box(PAINT, a, b, 0.05, 17.6, -1.5, 3.1, STONE, "tul")
    m.box(PAINT, a, b + 0.15, 0.0, 17.75, 3.1, 3.38, FELT, "u")
    m.box(PAINT, a + 1.6, b - 1.2, 0.0, 0.06, 2.45, 3.0, 16, "b")
    m.box(PAINT, a + 1.6, b - 1.2, 0.0, 0.06, 0.1, 2.42, 18, "b")
    # rear deck and stair at the east end
    m.box(PAINT, x0 - 1.3, x0, D - 1.0, D + 1.6, 3.0, 3.2, CONC)
    if not FAR:
        for i in range(10):
            m.box(PAINT, x0 - 1.25, x0 - 0.05, D - 1.0 - 0.28 * (i + 1), D - 1.0 - 0.28 * i, 2.7 - 0.3 * i, 3.0 - 0.3 * i, CONC)
    for i in range(6):
        door(m, x0 + bay * i + 1.2, side="b", at=D, z=3.2, glazed=0.5)


# ---------------------------------------------------------------- the parts that vary the houses
def part_hood(m):
    """Shallow tiled hood, 2 m wide (stretched where two doors share it)."""
    lean(m, -1.0, 1.0, 0, 0.9, 2.95, 0.42)
    if not FAR:
        for x in (-0.85, 0.85):
            m.poly(PAINT, [(x, 0, 2.1), (x, -0.75, 2.52), (x, 0, 2.6)], (-1, 0, 0), WHITE)
            m.poly(PAINT, [(x, 0, 2.1), (x, -0.75, 2.52), (x, 0, 2.6)], (1, 0, 0), WHITE)


def part_glazed(m):
    """White glazed porch 2 x 1.2 m."""
    d = 1.2
    m.box(BRICK, -1.0, 1.0, -d, 0, -1.4, 0.12, 0, "tub")
    m.box(PAINT, -1.0, 1.0, -d, 0, 0.12, 0.55, WHITE, "tub")
    m.box(PAINT, -1.0, 1.0, -d, 0, 2.15, 2.4, WHITE, "tub")
    m.poly(GLASS, [(-0.98, -d + 0.03, 0.5), (0.98, -d + 0.03, 0.5), (0.98, -d + 0.03, 2.2), (-0.98, -d + 0.03, 2.2)], (0, -1, 0), 1)
    for x, s in ((-0.97, -1), (0.97, 1)):
        m.poly(GLASS, [(x, -d, 0.5), (x, 0, 0.5), (x, 0, 2.2), (x, -d, 2.2)], (s, 0, 0), 1)
    if not FAR:
        for x in (-1.0, -0.1, 0.78, 0.92):
            m.box(PAINT, x, x + 0.08, -d, -d + 0.08, 0.5, 2.2, WHITE, "tu")
        for x in (-1.0, 0.92):
            m.box(PAINT, x, x + 0.08, -0.62, -0.54, 0.5, 2.2, WHITE, "tu")
        m.box(PAINT, -0.02, 0.8, -d - 0.02, -d + 0.02, 0.0, 0.95, WHITE, "b")
    lean(m, -1.1, 1.1, 0, d + 0.12, 2.75, 0.35)


def part_brick(m):
    """Hipped brick porch 2 x 1.3 m."""
    d = 1.3
    walls(m, -1.0, 1.0, -d, 0, 2.3, skip="tub", z0=-1.4)
    door(m, -0.35, at=-d, glazed=0.4)
    window(m, 0.6, 1.15, 0.5, 0.9, 1, at=-d)
    o = 0.15
    z = 2.3
    m.poly(ROOF, [(-1 - o, -d - o, z), (1 + o, -d - o, z), (0.45, 0, z + 0.65), (-0.45, 0, z + 0.65)], (0, -1, 1))
    for s in (-1, 1):
        m.poly(ROOF, [(s * (1 + o), -d - o, z), (s * (1 + o), 0, z), (s * 0.45, 0, z + 0.65)], (s, 0, 1))
        m.poly(PAINT, [(s * (1 + o), -d - o, z - 0.12), (s * (1 + o), 0, z - 0.12), (s * (1 + o), 0, z), (s * (1 + o), -d - o, z)], (s, 0, 0), WHITE)
    m.poly(PAINT, [(-1 - o, -d - o, z - 0.12), (1 + o, -d - o, z - 0.12), (1 + o, -d - o, z), (-1 - o, -d - o, z)], (0, -1, 0), WHITE)


def part_canopy(m):
    m.box(PAINT, -1.1, 1.1, -0.95, 0, 2.38, 2.52, WHITE, "b")
    if not FAR:
        for x in (-1.0, 1.0):
            m.box(PAINT, x - 0.04, x + 0.04, -0.9, -0.82, 0, 2.38, WHITE, "tu")


def part_pent(m):
    """Tiled pent roof, 1 m of it, stretched along the front."""
    lean(m, -0.5, 0.5, 0, 0.95, 3.0, 0.45)


def part_solar(m):
    """Dark panels lying in the plane z = 0, 1 x 1 m, stretched and tilted to the roof."""
    m.box(PAINT, -0.5, 0.5, -0.5, 0.5, 0.05, 0.12, 22, "u")
    if not FAR:
        for i in range(1, 4):
            m.box(PAINT, -0.5 + i / 4 - 0.004, -0.5 + i / 4 + 0.004, -0.5, 0.5, 0.12, 0.125, 12, "u")
        m.box(PAINT, -0.5, 0.5, -0.006, 0.006, 0.12, 0.125, 12, "u")


def part_annex_flat(m):
    """Flat-roofed garage or addition, 1 x 1 m plan from y = 0 back, 2.45 m high."""
    m.box(BRICK, -0.5, 0.5, 0, 1, -1.5, 2.3, 0, "tu")
    m.box(PAINT, -0.51, 0.51, -0.01, 1.01, 2.3, 2.5, FELT, "u")


def part_annex_hip(m):
    m.box(BRICK, -0.5, 0.5, 0, 1, -1.5, 2.35, 0, "tu")
    a, b, p, q, z = -0.54, 0.54, -0.06, 1.04, 2.3
    r0, r1 = (-0.15, 0.5, 3.25), (0.15, 0.5, 3.25)
    m.poly(ROOF, [(a, p, z), (b, p, z), r1, r0], (0, -1, 1)); m.poly(ROOF, [(a, q, z), (b, q, z), r1, r0], (0, 1, 1))
    m.poly(ROOF, [(a, p, z), (a, q, z), r0], (-1, 0, 1)); m.poly(ROOF, [(b, p, z), (b, q, z), r1], (1, 0, 1))
    if not FAR:
        ring_faces(m, PAINT, (a, b, p, q, z - 0.13), (a, b, p, q, z), WHITE, 0)


def part_annex_two(m):
    """Two-storey side addition with a hipped roof a little lower than the house's."""
    m.box(BRICK, -0.5, 0.5, 0, 1, -1.5, 4.9, 0, "tu")
    a, b, p, q, z = -0.53, 0.53, -0.03, 1.03, 4.85
    r0, r1 = (-0.15, 0.5, 6.5), (0.15, 0.5, 6.5)
    m.poly(ROOF, [(a, p, z), (b, p, z), r1, r0], (0, -1, 1)); m.poly(ROOF, [(a, q, z), (b, q, z), r1, r0], (0, 1, 1))
    m.poly(ROOF, [(a, p, z), (a, q, z), r0], (-1, 0, 1)); m.poly(ROOF, [(b, p, z), (b, q, z), r1], (1, 0, 1))
    if not FAR:
        ring_faces(m, PAINT, (a, b, p, q, z - 0.13), (a, b, p, q, z), WHITE, 0)


def part_gdoor(m):
    """Garage door 2.2 x 2 m."""
    m.box(PAINT, -1.1, 1.1, -0.04, 0, 0, 2.02, GDOOR, "bu")
    if not FAR:
        for i in range(1, 5):
            m.box(PAINT, -1.06, 1.06, -0.05, -0.04, i * 0.4 - 0.012, i * 0.4 + 0.012, CONC, "blr")
        m.box(PAINT, -1.18, 1.18, -0.05, 0, 2.02, 2.1, WHITE, "b")


def part_win(m):
    """One casement window 1.3 x 1.1 m, sill at 0."""
    window(m, 0, 0, 1.3, 1.1, 2)


# Additions: 1 x 1 m plan, x across, y from 0 (its own front) back to 1; placed and stretched by the script.
def roofed(m, pts, out):
    m.poly(ROOF, pts, out)


def part_annex_lean(m):
    """Front addition under one slope that rises to the house wall."""
    for x, o in ((-0.5, -1), (0.5, 1)):
        m.poly(BRICK, [(x, 0, -1.5), (x, 1, -1.5), (x, 1, 3.0), (x, 0, 2.35)], (o, 0, 0))
        m.poly(PAINT, [(x * 1.04, -0.12, 2.22), (x * 1.04, 1, 3.0), (x * 1.04, 1, 3.12), (x * 1.04, -0.12, 2.38)], (o, 0, 0), WHITE)
    m.poly(BRICK, [(-0.5, 0, -1.5), (0.5, 0, -1.5), (0.5, 0, 2.35), (-0.5, 0, 2.35)], (0, -1, 0))
    m.poly(ROOF, [(-0.52, -0.12, 2.38), (0.52, -0.12, 2.38), (0.52, 1, 3.12), (-0.52, 1, 3.12)], (0, -1, 1))
    m.poly(PAINT, [(-0.52, -0.12, 2.22), (0.52, -0.12, 2.22), (0.52, -0.12, 2.38), (-0.52, -0.12, 2.38)], (0, -1, 0), WHITE)


def ridge_x(m, ze, zr, z0=-1.5, white=True, mat=BRICK):
    """Walls and pitched roof with the ridge across the front."""
    m.box(mat, -0.5, 0.5, 0, 1, z0, ze, 0, "tu")
    e = 0.05
    k = (zr - ze) / 0.5
    for x, o in ((-0.5, -1), (0.5, 1)):
        m.poly(mat, [(x, 0, ze), (x, 1, ze), (x, 0.5, zr)], (o, 0, 0))
        for y in (-e, 1 + e):
            m.poly(PAINT, [(x * 1.04, y, ze - e * k - 0.06), (x * 1.04, 0.5, zr - 0.06), (x * 1.04, 0.5, zr + 0.14), (x * 1.04, y, ze - e * k + 0.14)], (o, 0, 0), WHITE if white else CONC)
    for y, o in ((-e, -1), (1 + e, 1)):
        m.poly(ROOF, [(-0.52, y, ze - e * k + 0.13), (0.52, y, ze - e * k + 0.13), (0.52, 0.5, zr + 0.13), (-0.52, 0.5, zr + 0.13)], (0, o, 1))
        m.poly(PAINT, [(-0.52, y, ze - e * k), (0.52, y, ze - e * k), (0.52, y, ze - e * k + 0.13), (-0.52, y, ze - e * k + 0.13)], (0, o, 0), WHITE)


def part_annex_gab(m):
    ridge_x(m, 2.4, 3.85)


def part_annex_gx(m):
    ridge_x(m, 4.75, 5.95)


def part_annex_half(m):
    """One and a half storeys: steep roof with a tiled dormer in it."""
    ridge_x(m, 2.6, 5.5)
    a, b, y0, y1 = -0.27, 0.27, 0.06, 0.5
    m.poly(HUNG, [(a, y0, 2.9), (b, y0, 2.9), (b, y0, 4.5), (a, y0, 4.5)], (0, -1, 0))
    for x, o in ((a, -1), (b, 1)):
        m.poly(HUNG, [(x, y0, 2.9), (x, y1, 5.3), (x, y0, 4.5)], (o, 0, 0))
    m.poly(ROOF, [(a - 0.03, y0 - 0.03, 4.55), (b + 0.03, y0 - 0.03, 4.55), (b + 0.03, y1, 5.45), (a - 0.03, y1, 5.45)], (0, -1, 2))
    m.poly(PAINT, [(a - 0.03, y0 - 0.03, 4.4), (b + 0.03, y0 - 0.03, 4.4), (b + 0.03, y0 - 0.03, 4.55), (a - 0.03, y0 - 0.03, 4.55)], (0, -1, 0), WHITE)


def part_annex_gaf(m):
    """Garage or shed with its gable to the front."""
    m.box(BRICK, -0.5, 0.5, 0, 1, -1.0, 2.2, 0, "tu")
    for y, o in ((0, -1), (1, 1)):
        m.poly(BRICK, [(-0.5, y, 2.2), (0.5, y, 2.2), (0, y, 3.0)], (0, o, 0))
    for s in (-1, 1):
        m.poly(ROOF, [(s * 0.54, -0.03, 2.2), (s * 0.54, 1.03, 2.2), (0, 1.03, 3.08), (0, -0.03, 3.08)], (s, 0, 1))
        m.poly(PAINT, [(s * 0.54, -0.03, 2.08), (0, -0.03, 2.94), (0, -0.03, 3.08), (s * 0.54, -0.03, 2.2)], (0, -1, 0), WHITE)


def part_annex_dx(m, hung=False):
    """The tile-hung house carried on at its right end (the _m version at its left): hung front, hip, brick or hung end wall."""
    D = 7.65
    b0, b1, t0 = -0.175 / D, -0.05 / D, 0.48 / D
    e0, e1, et = (0.55, 0.515, 0.35) if hung else (0.5, 0.5, 0.5)      # the end wall at the foot of the tiles, a little up, at the eaves
    m.box(BRICK, -0.55, 0.5, 0, 1, -1.5, 2.62, 0, "tul")
    if hung:
        m.poly(HUNG, [(e0, b0, 2.6), (e0, 1 - b0, 2.6), (e1, 1 - b1, 2.86), (e1, b1, 2.86)], (1, 0, 0.3))
        m.poly(HUNG, [(e1, b1, 2.86), (e1, 1 - b1, 2.86), (et, 1 - t0, 4.95), (et, t0, 4.95)], (1, 0, 0.3))
        m.poly(PAINT, [(e0, b0, 2.55), (e0, 1 - b0, 2.55), (e0, 1 - b0, 2.6), (e0, b0, 2.6)], (1, 0, 0), WHITE)
    else:
        m.poly(BRICK, [(0.5, 0, 2.62), (0.5, 1, 2.62), (0.5, 1 - t0, 4.95), (0.5, t0, 4.95)], (1, 0, 0))
    r = et + 0.04
    t1 = t0 - 0.03
    for f, o in ((lambda y: y, -1), (lambda y: 1 - y, 1)):
        m.poly(HUNG, [(-0.56, f(b0), 2.6), (e0, f(b0), 2.6), (e1, f(b1), 2.86), (-0.55, f(b1), 2.86)], (0, o, 0.3))
        m.poly(HUNG, [(-0.55, f(b1), 2.86), (e1, f(b1), 2.86), (et, f(t0), 4.95), (-0.73, f(t0), 4.95)], (0, o, 0.3))
        m.poly(PAINT, [(-0.56, f(b0), 2.55), (e0, f(b0), 2.55), (e0, f(b0), 2.6), (-0.56, f(b0), 2.6)], (0, o, 0), WHITE)
        m.poly(PAINT, [(-0.7, f(t1), 4.86), (r, f(t1), 4.86), (r, f(t1), 4.98), (-0.7, f(t1), 4.98)], (0, o, 0), DARK)
        m.poly(PAINT, [(-0.7, f(t1), 4.86), (r, f(t1), 4.86), (r, f(t0 + 0.02), 4.86), (-0.7, f(t0 + 0.02), 4.86)], (0, 0, -1), DARK)
        m.poly(ROOF, [(-0.7, f(t1), 4.98), (r, f(t1), 4.98), (-0.55, 0.5, 6.92), (-2.0, 0.5, 6.92)], (0, o, 1))
    m.poly(ROOF, [(r, t1, 4.98), (r, 1 - t1, 4.98), (-0.55, 0.5, 6.92)], (1, 0, 1))
    m.poly(PAINT, [(r, t1, 4.86), (r, 1 - t1, 4.86), (r, 1 - t1, 4.98), (r, t1, 4.98)], (1, 0, 0), DARK)
    m.poly(PAINT, [(et - 0.02, t1, 4.86), (et - 0.02, 1 - t1, 4.86), (r, 1 - t1, 4.86), (r, t1, 4.86)], (0, 0, -1), DARK)


def part_annex_dxh(m):
    part_annex_dx(m, True)

def part_annex_bend(m):
    """Brick end wall in place of the hung one, for a right end (_m: left)."""
    m.box(BRICK, -0.5, 0.5, 0, 1, 0, 4.9, 0, "tul")
    m.poly(ROOF, [(0.54, -0.01, 4.9), (0.54, 1.01, 4.9), (-0.5, 1.01, 5.55), (-0.5, -0.01, 5.55)], (1, 0, 1))
    for y, o in ((-0.01, -1), (1.01, 1)):
        m.poly(PAINT, [(0.54, y, 4.86), (-0.5, y, 4.86), (-0.5, y, 5.55), (0.54, y, 4.9)], (0, o, 0), WHITE)


def part_annex_side(m):
    """Side part under one slope falling away from the house, for a right end (_m: left)."""
    for y, o in ((0, -1), (1, 1)):
        m.poly(BRICK, [(-0.5, y, -1.5), (0.5, y, -1.5), (0.5, y, 2.4), (-0.5, y, 4.8)], (0, o, 0))
        m.poly(PAINT, [(-0.5, y + o * 0.02, 4.78), (0.55, y + o * 0.02, 2.26), (0.55, y + o * 0.02, 2.42), (-0.5, y + o * 0.02, 4.94)], (0, o, 0), WHITE)
    m.poly(BRICK, [(0.5, 0, -1.5), (0.5, 1, -1.5), (0.5, 1, 2.4), (0.5, 0, 2.4)], (1, 0, 0))
    m.poly(ROOF, [(-0.5, -0.02, 4.94), (-0.5, 1.02, 4.94), (0.55, 1.02, 2.42), (0.55, -0.02, 2.42)], (1, 0, 1))


def part_annex_fall(m):
    """Rear half of the corner bungalows: high at y = 0, falling to the back, boarded sides."""
    for x, o in ((-0.5, -1), (0.5, 1)):
        m.poly(HUNG, [(x, 0, -1.5), (x, 1, -1.5), (x, 1, 2.35), (x, 0, 3.95)], (o, 0, 0))
        m.poly(PAINT, [(x * 1.03, -0.02, 3.86), (x * 1.03, 1.04, 2.2), (x * 1.03, 1.04, 2.42), (x * 1.03, -0.02, 4.08)], (o, 0, 0), WHITE)
    m.poly(HUNG, [(-0.5, 1, -1.5), (0.5, 1, -1.5), (0.5, 1, 2.35), (-0.5, 1, 2.35)], (0, 1, 0))
    m.poly(HUNG, [(-0.5, 0, -1.5), (0.5, 0, -1.5), (0.5, 0, 3.95), (-0.5, 0, 3.95)], (0, -1, 0))
    m.poly(ROOF, [(-0.515, -0.02, 4.08), (0.515, -0.02, 4.08), (0.515, 1.04, 2.42), (-0.515, 1.04, 2.42)], (0, 1, 1))


def part_annex_port(m):
    """Flat white carport."""
    m.box(PAINT, -0.5, 0.5, 0, 1, 2.3, 2.46, WHITE)
    for x in (-0.47, 0.44):
        for y in (0.02, 0.95):
            m.box(PAINT, x, x + 0.03, y, y + 0.015, -1.0, 2.3, WHITE, "tu")


def part_annex_dorm(m):
    """Flat-topped box in the roof or on the upper floor."""
    m.box(BRICK, -0.5, 0.5, 0, 1, 3.1, 5.25, 0, "t")
    m.box(PAINT, -0.52, 0.52, -0.02, 1.02, 5.25, 5.4, FELT)


def part_patch(m):
    """A new face for the ground floor of a front: hides the type's own door and windows."""
    m.box(BRICK, -0.5, 0.5, 0, 1, -1.5, 2.5, 0, "ub")


def part_upatch(m):
    """The same for the upper floor of a flat front, tile-hung."""
    m.box(HUNG, -0.5, 0.5, 0, 1, 2.6, 5.12, 0, "b")


def hung_strip(m, z0, z1):
    P = [(-0.155, 2.6), (-0.03, 2.86), (0.5, 4.95)]
    def y(z):
        for a, b in zip(P, P[1:]):
            if z <= b[1]:
                return a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) - 0.025
    zs = [z0] + [p[1] for p in P if z0 < p[1] < z1] + [z1]
    for a, b in zip(zs, zs[1:]):
        m.poly(HUNG, [(-0.5, y(a), a), (0.5, y(a), a), (0.5, y(b), b), (-0.5, y(b), b)], (0, -1, 0.3))


def part_hpan(m):
    """Other tiles on one home of a hung row, 1 m of it."""
    hung_strip(m, 2.61, 4.9)


def part_hpanu(m):
    hung_strip(m, 3.45, 4.9)


def part_hwin(m):
    """Small window in its white casing on the leaning tiles, sill at 0 (3.47 above the floor)."""
    if not FAR:
        m.box(PAINT, -0.7, 0.7, -0.03, 0.5, -0.05, 1.33, WHITE, "b")
    window(m, 0, 0, 1.3, 1.26, 2, at=-0.03, top=0.38, sill=False)


def part_bay(m):
    """Square bay 2.1 m wide on a brick base."""
    m.box(BRICK, -1.05, 1.05, -0.6, 0, -1.5, 0.8, 0, "tub")
    m.box(PAINT, -1.12, 1.12, -0.68, 0, 2.15, 2.38, WHITE, "b")
    m.box(PAINT, -1.05, 1.05, -0.6, 0, 0.8, 2.15, WHITE, "tub")
    window(m, 0, 0.84, 1.98, 1.29, 4, at=-0.6, top=0.4)
    if not FAR:
        for s in (-1, 1):
            m.poly(GLASS, [(s * 1.062, -0.5, 0.95), (s * 1.062, -0.1, 0.95), (s * 1.062, -0.1, 2.05), (s * 1.062, -0.5, 2.05)], (s, 0, 0), 1)


def part_pdoor(m):
    door(m, 0, glazed=0.5)


def part_tread(m):
    """One step, 1 x 1 x 1 m, top at 0."""
    m.box(PAINT, -0.5, 0.5, -1, 0, -1, 0, CONC, "u")


def part_chim(m):
    chimney(m, 0, 0, -0.6, 2.0, 0.9, 0.62, 2)


def part_rlight(m):
    """Roof window 0.8 x 1.1 m lying in the plane z = 0."""
    m.box(PAINT, -0.42, 0.42, -0.57, 0.57, 0, 0.09, DARK, "u")
    m.poly(GLASS, [(-0.35, -0.5, 0.1), (0.35, -0.5, 0.1), (0.35, 0.5, 0.1), (-0.35, 0.5, 0.1)], (0, 0, 1), 1)


def part_awning(m):
    """Striped blind over a window, 1 m of it."""
    m.poly(PAINT, [(-0.5, -0.85, 1.75), (0.5, -0.85, 1.75), (0.5, -0.02, 2.35), (-0.5, -0.02, 2.35)], (0, -1, 1), 23)
    m.poly(PAINT, [(-0.5, -0.85, 1.75), (0.5, -0.85, 1.75), (0.5, -0.02, 2.33), (-0.5, -0.02, 2.33)], (0, 1, -1), 23)
    m.poly(PAINT, [(-0.5, -0.86, 1.55), (0.5, -0.86, 1.55), (0.5, -0.86, 1.75), (-0.5, -0.86, 1.75)], (0, -1, 0), 23)
    for x, o in ((-0.5, -1), (0.5, 1)):
        m.poly(PAINT, [(x, -0.85, 1.6), (x, -0.02, 1.75), (x, -0.02, 2.35), (x, -0.85, 1.75)], (o, 0, 0), 23)


def part_gabhood(m):
    """Small white gabled porch roof on brackets."""
    front_gable(m, 0, 1.7, -0.9, 0.05, 2.35, 0.6, 0.12, wall=PAINT, wpart=WHITE)


def porch_g(m, mat, part):
    p0, p1, d = -1.0, 1.25, 1.35
    m.box(BRICK, p0, p1, -d, 0, -1.5, 0.12, 0, "tub")
    m.box(mat, p0, p1, -d, 0, 0.12, 2.35, part, "tub")
    front_gable(m, (p0 + p1) / 2, p1 - p0, -d, 0.05, 2.35, 0.62, 0.15, wall=PAINT, wpart=WHITE)
    door(m, p0 + 0.7, at=-d, glazed=0.45)
    window(m, p1 - 0.55, 1.15, 0.7, 0.9, 1, at=-d)


def part_gporch_w(m):
    porch_g(m, PAINT, WHITE)


def part_gporch_b(m):
    porch_g(m, BRICK, 0)

PARTS = ("annex_lean", "annex_gab", "annex_gx", "annex_half", "annex_gaf", "annex_dx", "annex_dxh", "annex_bend", "annex_side", "annex_fall", "annex_port", "annex_dorm", "patch", "upatch",
         "hpan", "hpanu", "hwin", "bay", "pdoor", "tread", "chim", "rlight", "awning", "gabhood", "gporch_w", "gporch_b")
TYPES = {"d": type_d, "dq": lambda m: type_d(m, quad=True), "d3": lambda m: type_d(m, 21.8, 3), "k2": type_k2, "v": type_v, "d4": lambda m: type_d(m, 27.4, 4), "a": type_a, "b": type_b, "b2": type_b2, "c": type_c, "e": type_e, "f": type_f, "h": type_h,
         "p": type_p, "g": type_g, "k": type_k, "j": type_j, "t": type_t, "t1": type_t1, "tg": type_tg,
         "hood": part_hood, "glazed": part_glazed, "brick": part_brick, "canopy": part_canopy, "pent": part_pent, "solar": part_solar,
         "annex_flat": part_annex_flat, "annex_hip": part_annex_hip, "annex_two": part_annex_two, "gdoor": part_gdoor, "win": part_win}
for p in PARTS:
    TYPES[p] = globals()["part_" + p]
MIRROR = ("b", "b2", "c", "annex_dx", "annex_dxh", "annex_bend", "annex_side")


def emit(m, name, mirror=False):
    mats = []
    verts, faces, idx, uvs = [], [], [], []
    for mat, pts, part in m.f:
        if mirror:
            pts = [(-p[0], p[1], p[2]) for p in reversed(pts)]
        if mat not in mats:
            mats.append(mat)
        b = len(verts)
        verts += pts
        faces.append(list(range(b, b + len(pts))))
        idx.append(mats.index(mat))
        uvs += [part] * len(pts)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    for k in mats:
        mt = bpy.data.materials.get(k) or bpy.data.materials.new(k)
        me.materials.append(mt)
    for p, i in zip(me.polygons, idx):
        p.material_index = i
    lay = me.uv_layers.new(name="part")
    for l in me.loops:
        lay.data[l.index].uv = (float(uvs[l.vertex_index]), 0.0)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    tri = sum(len(f) - 2 for f in faces)
    xs, ys, zs = zip(*verts)
    log.append("%-14s %5d tris %d surfaces  x %.2f..%.2f  z(front +) %.2f..%.2f  h %.2f..%.2f" % (name, tri, len(mats), min(xs), max(xs), -max(ys), -min(ys), min(zs), max(zs)))


try:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for nm, fn in TYPES.items():
        for far in (False, True):
            FAR = far
            m = M(nm)
            fn(m)
            emit(m, nm + ("_far" if far else ""))
            if nm in MIRROR:
                emit(m, nm + "_m" + ("_far" if far else ""), True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_materials="EXPORT", export_image_format="NONE", export_apply=True)
    log.append("DONE")
except Exception:
    log.append(traceback.format_exc())
open(LOG, "w").write("\n".join(log) + "\n")