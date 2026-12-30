# Isle of Grain coast, outside the village: the two emplacements of the shore battery on their
# mapped outlines, the sheds at the end of Smithfield Road, and the small things round the beach car park.
# Notes: the survey of 24 and 25 December 2026 (beach end 2012, 2025 and 2026; sea wall and battery from visitors' pictures
# of 2021, the battery only from a distance). The sheds were NOT seen: plain versions true to the
# mapped outline and the LIDAR heights.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_grain_coast.py     (log: lm_sv_grain_coast.log)
# Axes: Blender x = game x, Blender -y = game z, z up. Sheds are built in their own frame: x runs left to right
# along the street front as seen from the street, y goes into the house, (0, 0, 0) is the front left corner.
import bpy, math, os, sys, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

P = "lm_sv_grain_coast"
BRICK, CONC, CONC2, STONE, TIMBER, CLAD, SHEET, GRASS = (P + s for s in (
    "_brick", "_conc", "_conc_dk", "_stone", "_timber", "_clad", "_sheet", "_grass"))
GLASS, LIT, LAMP = P + "_glass", P + "_glass_lit", P + "_lamp"
WOOD, ROCK = "#4b4138", P + "_rock"
WHITE, LEAD, DARK, GREEN, STEEL = "#e9e8e2", "#b9bab6", "#23262a", "#2f5a3c", "#747c76"
FAR = False
V, FC, MT, KEYS = [], [], [], []


def face(key, pts):
    if key not in KEYS:
        KEYS.append(key)
    b = len(V)
    V.extend(pts)
    FC.append(tuple(range(b, b + len(pts))))
    MT.append(KEYS.index(key))


def box(key, x0, x1, y0, y1, z0, z1, skip="D"):
    """skip: faces left out, of D(own) U(p) F(-y) B(+y) L(-x) R(+x)"""
    if "F" not in skip: face(key, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)])
    if "B" not in skip: face(key, [(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)])
    if "L" not in skip: face(key, [(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)])
    if "R" not in skip: face(key, [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)])
    if "U" not in skip: face(key, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)])
    if "D" not in skip: face(key, [(x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0)])


def rbox(key, cx, cy, z0, sx, sy, sz, a=0.0, skip="D", bevel=0.0):
    """A box turned by a (radians) about its middle."""
    c, s = math.cos(a), math.sin(a)
    n = len(FC)
    v0 = len(V)
    if bevel:
        k = [(-sx / 2, -sy / 2), (sx / 2, -sy / 2), (sx / 2, sy / 2), (-sx / 2, sy / 2)]
        i = [(x - math.copysign(bevel, x), y - math.copysign(bevel, y)) for x, y in k]
        for q in range(4):
            r = (q + 1) % 4
            face(key, [(*k[q], z0), (*k[r], z0), (*k[r], z0 + sz - bevel), (*k[q], z0 + sz - bevel)])
            face(key, [(*k[q], z0 + sz - bevel), (*k[r], z0 + sz - bevel), (*i[r], z0 + sz), (*i[q], z0 + sz)])
        face(key, [(*p, z0 + sz) for p in i])
    else:
        box(key, -sx / 2, sx / 2, -sy / 2, sy / 2, z0, z0 + sz, skip)
    for q in range(v0, len(V)):
        x, y, z = V[q]
        V[q] = (cx + x * c - y * s, cy + x * s + y * c, z)
    return n


def post(key, cx, cy, z0, z1, r, n=8, r1=None):
    r1 = r if r1 is None else r1
    a = [math.tau * i / n for i in range(n)]
    for i in range(n):
        p, q = a[i], a[(i + 1) % n]
        face(key, [(cx + r * math.cos(p), cy + r * math.sin(p), z0), (cx + r * math.cos(q), cy + r * math.sin(q), z0),
                   (cx + r1 * math.cos(q), cy + r1 * math.sin(q), z1), (cx + r1 * math.cos(p), cy + r1 * math.sin(p), z1)])
    face(key, [(cx + r1 * math.cos(p), cy + r1 * math.sin(p), z1) for p in a])


def prism(key, ring, z0, z1, top=True):
    """Upright walls on an outline (any winding) with a flat top."""
    ar = sum(ring[i][0] * ring[(i + 1) % len(ring)][1] - ring[(i + 1) % len(ring)][0] * ring[i][1] for i in range(len(ring)))
    r = ring if ar > 0 else ring[::-1]
    for i in range(len(r)):
        a, b = r[i], r[(i + 1) % len(r)]
        face(key, [(*a, z0), (*b, z0), (*b, z1), (*a, z1)])
    if top:
        from mathutils.geometry import tessellate_polygon
        from mathutils import Vector
        for t in tessellate_polygon([[Vector((*p, 0)) for p in r]]):
            p = [r[i] for i in t]
            if (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]) < 0:
                p = p[::-1]
            face(key, [(*q, z1) for q in p])
    return r


def on(side, r, u, z, out):
    """A point on a wall of rectangle r = (x0, x1, y0, y1); u is metres along it from its left end seen from outside."""
    x0, x1, y0, y1 = r
    return {"F": (x0 + u, y0 - out, z), "B": (x1 - u, y1 + out, z), "L": (x0 - out, y1 - u, z), "R": (x1 + out, y0 + u, z)}[side]


def slab(key, side, r, u0, u1, z0, z1, a, b):
    """A flat piece standing from `a` to `b` proud of a wall."""
    g = lambda u, z, o: on(side, r, u, z, o)
    face(key, [g(u0, z0, b), g(u1, z0, b), g(u1, z1, b), g(u0, z1, b)])
    if b - a > 0.015:
        face(key, [g(u0, z1, b), g(u1, z1, b), g(u1, z1, a), g(u0, z1, a)])
        face(key, [g(u0, z0, a), g(u1, z0, a), g(u1, z0, b), g(u0, z0, b)])
        face(key, [g(u0, z0, a), g(u0, z0, b), g(u0, z1, b), g(u0, z1, a)])
        face(key, [g(u1, z0, b), g(u1, z0, a), g(u1, z1, a), g(u1, z1, b)])


def strip(key, side, r, p, q, w, out):
    dx, dz = q[0] - p[0], q[1] - p[1]
    l = math.hypot(dx, dz)
    nx, nz = -dz / l * w / 2, dx / l * w / 2
    face(key, [on(side, r, p[0] - nx, p[1] - nz, out), on(side, r, q[0] - nx, q[1] - nz, out),
               on(side, r, q[0] + nx, q[1] + nz, out), on(side, r, p[0] + nx, p[1] + nz, out)])


def window(side, r, u, z, w, h, panes=2, lattice=False, lit=False):
    slab(LIT if lit else GLASS, side, r, u, u + w, z, z + h, 0.0, 0.012)
    if FAR:
        return
    t = 0.075
    for a in ((u - t, u + w + t, z - t, z), (u - t, u + w + t, z + h, z + h + t), (u - t, u, z, z + h), (u + w, u + w + t, z, z + h)):
        slab(WHITE, side, r, *a, 0.0, 0.06)
    pw = w / panes
    for i in range(1, panes):
        slab(WHITE, side, r, u + pw * i - 0.035, u + pw * i + 0.035, z, z + h, 0.0, 0.05)
    slab(WHITE, side, r, u - 0.12, u + w + 0.12, z - 0.14, z - t, 0.0, 0.13)
    if lattice:      # leaded diamonds: lines at 55 degrees both ways, cut to each pane
        k, step = 1.45, 0.34
        for i in range(panes):
            x0, x1 = u + pw * i + 0.03, u + pw * (i + 1) - 0.03
            for sg in (1, -1):
                n0, n1 = sorted((z - sg * k * x0, z + h - sg * k * x1)) if sg > 0 else sorted((z + k * x0, z + h + k * x1))
                c = min(z - sg * k * x0, z - sg * k * x1) + step * k * 0.5
                while c < max(z + h - sg * k * x0, z + h - sg * k * x1):
                    pts = []
                    for x in (x0, x1):
                        y = sg * k * x + c
                        if z <= y <= z + h: pts.append((x, y))
                    for y in (z, z + h):
                        x = (y - c) / (sg * k)
                        if x0 < x < x1: pts.append((x, y))
                    if len(pts) >= 2 and math.dist(pts[0], pts[1]) > 0.08:
                        strip(LEAD, side, r, min(pts[:2]), max(pts[:2]), 0.016, 0.018)
                    c += step * k


def door(side, r, u, z, w, h, col):
    slab(col, side, r, u, u + w, z, z + h, 0.0, 0.03)
    if not FAR:
        slab(WHITE, side, r, u - 0.08, u, z, z + h + 0.08, 0.0, 0.07)
        slab(WHITE, side, r, u + w, u + w + 0.08, z, z + h + 0.08, 0.0, 0.07)
        slab(WHITE, side, r, u, u + w, z + h, z + h + 0.08, 0.0, 0.07)
        slab(GLASS, side, r, u + 0.2, u + w - 0.2, z + h * 0.62, z + h - 0.2, 0.0, 0.04)


def roof(key, x0, x1, y0, y1, z, rise, hip0=0.0, hip1=0.0, over=0.3, wall=None, axis="x"):
    """Pitched roof, ridge along `axis`. hip0 / hip1: how far the ridge stops short of each end (0 = a gable, whose
    triangle is filled with `wall`)."""
    sw = (lambda p: p) if axis == "x" else (lambda p: (p[1], p[0], p[2]))
    if axis != "x":
        x0, x1, y0, y1 = y0, y1, x0, x1
    def f(k, pts):
        pts = [sw(p) for p in pts]
        face(k, pts if axis == "x" else pts[::-1])
    ym, s = (y0 + y1) / 2, rise / ((y1 - y0) / 2)
    a0, a1 = x0 - (over if hip0 else 0.12), x1 + (over if hip1 else 0.12)
    b0, b1, ze = y0 - over, y1 + over, z - over * s
    r0, r1 = (x0 + hip0 if hip0 else a0), (x1 - hip1 if hip1 else a1)
    zr = z + rise
    f(key, [(a0, b0, ze), (a1, b0, ze), (r1, ym, zr), (r0, ym, zr)])
    f(key, [(a1, b1, ze), (a0, b1, ze), (r0, ym, zr), (r1, ym, zr)])
    if hip0: f(key, [(a0, b1, ze), (a0, b0, ze), (r0, ym, zr)])
    if hip1: f(key, [(a1, b0, ze), (a1, b1, ze), (r1, ym, zr)])
    if not hip0 and wall: f(wall, [(x0, y1, z), (x0, y0, z), (x0, ym, zr)])
    if not hip1 and wall: f(wall, [(x1, y0, z), (x1, y1, z), (x1, ym, zr)])
    # underside, so that an eaves is not see-through from below
    f(WHITE, [(a0, b1, ze - 0.02), (a1, b1, ze - 0.02), (a1, b0, ze - 0.02), (a0, b0, ze - 0.02)])
    if not FAR:
        for yy, sgn in ((b0, -1), (b1, 1)):      # gutter
            p = [(a0, yy, ze - 0.1), (a1, yy, ze - 0.1), (a1, yy, ze + 0.03), (a0, yy, ze + 0.03)]
            f(DARK, p if sgn < 0 else p[::-1])
        if not hip0: f(WHITE, [(a0, b1, ze - 0.12), (a0, b0, ze - 0.12), (a0, b0, ze + 0.04), (a0, ym, zr + 0.04), (a0, b1, ze + 0.04), (a0, b1, ze - 0.12), (a0, ym, zr - 0.14)][1:5] + [(a0, b1, ze - 0.12), (a0, ym, zr - 0.14)])
        if not hip1: f(WHITE, [(a1, b0, ze - 0.12), (a1, ym, zr - 0.14), (a1, b1, ze - 0.12), (a1, b1, ze + 0.04), (a1, ym, zr + 0.04), (a1, b0, ze + 0.04)][::-1][::-1])


def walls(key, r, z0, z1, skip="DU"):
    box(key, r[0], r[1], r[2], r[3], z0, z1, skip)


# ------------------------------------------------------------------------------------------------ battery and sheds
BO = (13357.0, -6457.0)
E1 = [13359.1, -6459.2, 13362.5, -6457.8, 13363.5, -6456.3, 13363.8, -6452.7, 13362.1, -6450.4, 13360.3, -6449.0, 13359.7, -6450.9, 13358.5, -6450.7, 13357.0, -6449.0, 13353.5, -6451.6, 13353.0, -6457.1, 13355.0, -6457.7, 13356.5, -6456.6, 13358.5, -6456.6, 13357.9, -6458.8]
E2 = [13350.3, -6484.6, 13348.2, -6481.8, 13348.9, -6478.1, 13353.9, -6478.3, 13354.5, -6478.1, 13355.0, -6475.8, 13357.3, -6476.1, 13357.1, -6478.4, 13359.3, -6479.1, 13359.4, -6480.8, 13359.4, -6481.6, 13357.6, -6484.8, 13355.5, -6486.1, 13353.4, -6486.0, 13353.8, -6483.9, 13351.8, -6483.5]
HUT = [13364.6, -6429.3, 13364.9, -6426.3, 13361.8, -6426.0, 13361.4, -6429.0]


def ring(a, o): return [(a[i] - o[0], -(a[i + 1] - o[1])) for i in range(0, len(a), 2)]


def grow(r, d):
    """Outline pushed out by d (mitred, for an outline running anticlockwise)."""
    out = []
    n = len(r)
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        u = [(b[1] - a[1]), -(b[0] - a[0])]; v = [(c[1] - b[1]), -(c[0] - b[0])]
        lu, lv = math.hypot(*u), math.hypot(*v)
        m = (u[0] / lu + v[0] / lv, u[1] / lu + v[1] / lv)
        k = max(0.6, (m[0] ** 2 + m[1] ** 2) / 2)
        out.append((b[0] + m[0] / k * d, b[1] + m[1] / k * d))
    return out


def panel(key, a, b, t0, t1, z0, z1, out=0.03):
    """A flat panel on the wall from a to b (t0..t1 of its length), facing right of a -> b (outside, anticlockwise)."""
    l = math.dist(a, b)
    n = ((b[1] - a[1]) / l * out, -(b[0] - a[0]) / l * out)
    p = [(a[0] + (b[0] - a[0]) * t + n[0], a[1] + (b[1] - a[1]) * t + n[1]) for t in (t0, t1)]
    face(key, [(*p[0], z0), (*p[1], z0), (*p[1], z1), (*p[0], z1)])


def ground(x, z):
    """Fitted ground round the battery, from the 5 m table in the json."""
    x0, z0, g = GROUND
    a, b = min(max((x - x0) / 5, 0), len(g[0]) - 1.001), min(max((z - z0) / 5, 0), len(g) - 1.001)
    i, j = int(a), int(b); s, t = a - i, b - j
    return g[j][i] * (1 - s) * (1 - t) + g[j][i + 1] * s * (1 - t) + g[j + 1][i] * (1 - s) * t + g[j + 1][i + 1] * s * t


def battery():
    """The two emplacements and the free-standing box. From the sea wall (user picture, May 2021): low overgrown mounds
    with long dark concrete slab fronts and openings, and a small square dark lookout box on the bank. The concrete
    follows the mapped outline; earth lies over the roof and against the inland sides, up to the LIDAR ridge."""
    for a, z0, zw, zt, gnd, slot in ((E1, 3.0, 5.95, 7.4, 3.7, (13363.5, -6456.3, 13363.8, -6452.7)), (E2, 3.4, 5.95, 7.1, 3.95, (13357.6, -6484.8, 13359.4, -6481.6))):
        r = prism(CONC, ring(a, BO), z0, zw, top=False)
        s = grow(r, 0.3)
        prism(CONC2, s, zw, zw + 0.38, top=False)
        face(CONC2, [(x, y, zw) for x, y in s[::-1]])
        n = len(r)
        c = (sum(p[0] for p in r) / n, sum(p[1] for p in r) / n)
        ins = [(c[0] + (x - c[0]) * 0.55, c[1] + (y - c[1]) * 0.55) for x, y in s]
        rim = [(c[0] + (x - c[0]) * 0.93, c[1] + (y - c[1]) * 0.93) for x, y in s]
        for i in range(n):
            k = (i + 1) % n
            face(CONC2, [(*s[i], zw + 0.38), (*s[k], zw + 0.38), (*rim[k], zw + 0.38), (*rim[i], zw + 0.38)])
            face(GRASS, [(*rim[i], zw + 0.38), (*rim[k], zw + 0.38), (*ins[k], zt - 0.25), (*ins[i], zt - 0.25)])
            face(GRASS, [(*ins[i], zt - 0.25), (*ins[k], zt - 0.25), (*c, zt)])
        # earth against the inland (west) side: out from the slab to the ground
        out = []
        for x, y in s:
            d = math.hypot(x - c[0], y - c[1])
            u = ((x - c[0]) / d, (y - c[1]) / d)
            k = max(0.0, min(1.0, (-u[0] - 0.05) / 0.5))
            # the bank runs on down until its foot is well under the ground, which falls away inland
            d, foot = 3.4 * k, gnd - 0.4
            while k > 0:
                g = ground(BO[0] + x + u[0] * d, BO[1] - y - u[1] * d) - 0.3
                foot = min(gnd - 0.4, zw + 0.42 - 0.72 * d)
                if foot <= g or d > 9: break
                d += 0.1
            out.append((x + u[0] * d, y + u[1] * d, k, min(foot, gnd - 0.4)))
        for i in range(n):
            k = (i + 1) % n
            if out[i][2] > 0 or out[k][2] > 0:
                h0, h1 = ((zw + 0.42) * out[q][2] + (gnd - 0.4) * (1 - out[q][2]) for q in (i, k))
                face(GRASS, [(out[i][0], out[i][1], out[i][3]), (out[k][0], out[k][1], out[k][3]), (*s[k], h1), (*s[i], h0)])
        w = ring(list(slot), BO)
        for i in range(n):
            e = (r[i], r[(i + 1) % n])
            m = ((e[0][0] + e[1][0]) / 2 - c[0])
            l = math.dist(*e)
            if min(math.dist(e[0], w[0]) + math.dist(e[1], w[1]), math.dist(e[0], w[1]) + math.dist(e[1], w[0])) < 0.05:
                panel(DARK, *e, 0.1, 0.9, zw - 1.0, zw - 0.3)
            elif not FAR and m > 0 and l > 1.0:
                panel(CONC2, *e, 0.0, 1.0, zw - 0.75, zw - 0.71, 0.012)
    r = prism(CONC2, ring(HUT, BO), 2.9, 5.7, top=False)
    s = grow(r, 0.15)
    prism(CONC2, s, 5.7, 5.92)
    face(CONC2, [(x, y, 5.7) for x, y in s[::-1]])
    for i in range(4): panel(DARK, r[i], r[(i + 1) % 4], 0.2, 0.8, 5.0, 5.3)
    # half-buried slab roof further north by the wall path (seen, place by eye)
    x, y = 13373.0 - BO[0], -(-6680.0 - BO[1])
    rbox(CONC2, x, y, 2.6, 8.0, 5.0, 1.15, 0.12)


def shed_a():
    """Shed on the mapped outline (13360, -6824.5), 15.3 x 8.9 m, walls 4.0, ridge 5.6."""
    r = (0.0, 15.3, 0.0, 8.9)
    box(BRICK, *r, -0.4, 1.0, "DU"); box(CLAD, -0.03, 15.33, -0.03, 8.93, 1.0, 4.0, "DU")
    roof(SHEET, *r, 4.0, 1.6, 0, 0, 0.2, CLAD)
    c = (-0.03, 15.33, -0.03, 8.93)
    slab("#5b6a68", "F", c, 9.6, 13.4, 0.0, 3.3, 0.0, 0.05)
    if not FAR:
        for i in range(1, 11): slab("#4c5957", "F", c, 9.6, 13.4, i * 0.3, i * 0.3 + 0.03, 0.05, 0.07)
    slab("#4a5a52", "F", c, 6.9, 7.85, 0.0, 2.05, 0.0, 0.05)
    window("F", c, 1.2, 1.35, 1.8, 0.9, 2); window("F", c, 4.2, 1.35, 1.8, 0.9, 2); window("L", c, 3.4, 1.35, 1.8, 0.9, 2)


def shed_b():
    """Shed on the mapped outline (13364.6, -6856.7), 10.3 x 7.4 m, 2.6 to 3.0 m: nearly flat."""
    box(CLAD, 0, 10.3, 0, 7.4, -0.4, 2.6, "DU")
    face(SHEET, [(-0.2, -0.25, 2.55), (10.5, -0.25, 2.55), (10.5, 7.65, 3.05), (-0.2, 7.65, 3.05)])
    face(SHEET, [(-0.2, 7.65, 3.0), (10.5, 7.65, 3.0), (10.5, -0.25, 2.5), (-0.2, -0.25, 2.5)])
    face(CLAD, [(10.3, 7.4, 2.6), (0, 7.4, 2.6), (0, 7.4, 3.03), (10.3, 7.4, 3.03)])
    face(CLAD, [(0, 7.4, 2.6), (0, 0, 2.6), (0, 7.4, 3.03)]); face(CLAD, [(10.3, 0, 2.6), (10.3, 7.4, 2.6), (10.3, 7.4, 3.03)])
    r = (0, 10.3, 0, 7.4)
    slab("#5b6a68", "F", r, 1.4, 3.8, 0.0, 2.2, 0.0, 0.05); window("F", r, 6.2, 1.1, 1.6, 0.9, 2)


# ------------------------------------------------------------------------------------------------ small things
def leaf(cx, cz, y, s, tilt, key):
    c, t = math.cos(tilt), math.sin(tilt)
    pts = [(0, -1.0), (0.22, -0.5), (0.3, 0.0), (0.2, 0.55), (0, 1.0), (-0.2, 0.55), (-0.3, 0.0), (-0.22, -0.5)]
    q = lambda p, o: (cx + (p[0] * c - p[1] * t) * s, y - o, cz + (p[0] * t + p[1] * c) * s)
    n = len(pts)
    for i in range(n):      # each half rises to the midrib
        a, b = pts[i], pts[(i + 1) % n]
        face(key, [q(a, 0.004), q(b, 0.004), q((0, (a[1] + b[1]) / 2), 0.05)])


def beach(items, o):
    """Everything round the car park, set out in the world by lm_sv_grain_coast.gd's PROPS (kept in step with it)."""
    for kind, x, z, y, a in items:
        px, py, z0 = x - o[0], -(z - o[1]), y
        a = math.radians(a)
        c, s = math.cos(a), math.sin(a)
        v0 = len(V)
        if kind in ("stone", "leafstone"):
            rbox(STONE, 0, 0, -0.2, 1.45, 0.72, 0.92, 0.0, bevel=0.05)
            if kind == "leafstone" and not FAR:
                leaf(-0.3, 0.34, -0.36, 0.29, 0.5, STONE); leaf(0.3, 0.34, -0.36, 0.29, -0.45, STONE)
                n = len(V)
                leaf(0.0, 0.34, -0.36, 0.3, 1.2, STONE)
                for i in range(n, len(V)): V[i] = (-V[i][0], -V[i][1], V[i][2])
        elif kind == "bollard":
            box("#1d1f20", -0.085, 0.085, -0.085, 0.085, -0.3, 0.78, "DU"); face("#1d1f20", [(-.085, -.085, .78), (.085, -.085, .78), (0, 0, .86)])
            for q in (((.085, -.085), (.085, .085)), ((.085, .085), (-.085, .085)), ((-.085, .085), (-.085, -.085))): face("#1d1f20", [(*q[0], .78), (*q[1], .78), (0, 0, .86)])
        elif kind == "lamp":
            post(GREEN, 0, 0, -0.3, 1.2, 0.09, 8); post(GREEN, 0, 0, 1.2, 4.7, 0.055, 8, 0.045)      # swan neck, flat head, grey box
            q = [(0.0, 4.68), (-0.05, 4.95), (-0.2, 5.15), (-0.42, 5.2), (-0.62, 5.12)]
            for (a0, b0), (a1, b1) in zip(q, q[1:]):
                for x0, x1 in ((-0.04, 0.04),):
                    face(GREEN, [(x0, a0, b0 - .04), (x1, a0, b0 - .04), (x1, a1, b1 - .04), (x0, a1, b1 - .04)][::-1]); face(GREEN, [(x0, a0, b0 + .04), (x1, a0, b0 + .04), (x1, a1, b1 + .04), (x0, a1, b1 + .04)])
                    face(GREEN, [(x0, a0, b0 - .04), (x0, a0, b0 + .04), (x0, a1, b1 + .04), (x0, a1, b1 - .04)]); face(GREEN, [(x1, a0, b0 - .04), (x1, a1, b1 - .04), (x1, a1, b1 + .04), (x1, a0, b0 + .04)])
            box(GREEN, -0.15, 0.15, -1.1, -0.55, 5.03, 5.14, ""); box(LAMP, -0.11, 0.11, -1.05, -0.62, 5.005, 5.03, "U"); box(STEEL, -0.16, 0.16, -0.2, -0.06, 2.1, 2.6, "")
        elif kind == "lectern":
            for q in (-0.38, 0.38): box(WOOD, q - 0.05, q + 0.05, -0.05, 0.05, -0.3, 0.72)
            face(WOOD, [(-0.55, -0.33, 0.68), (0.55, -0.33, 0.68), (0.55, 0.3, 0.98), (-0.55, 0.3, 0.98)])
            face(WOOD, [(-0.55, 0.3, 0.9), (0.55, 0.3, 0.9), (0.55, -0.33, 0.6), (-0.55, -0.33, 0.6)])
            face(WOOD, [(-0.55, -0.33, 0.6), (0.55, -0.33, 0.6), (0.55, -0.33, 0.68), (-0.55, -0.33, 0.68)])
            for t in (0, 1):
                p = [(-0.49, -0.28), (0.49, -0.28), (0.49, 0.25), (-0.49, 0.25)] if not t else [(-0.42, 0.02), (0.05, 0.02), (0.05, 0.2), (-0.42, 0.2)]
                face("#d7dcd0" if not t else "#7fa08a", [(u, v, 0.68 + (v + 0.33) / 0.63 * 0.3 + 0.008 + t * 0.004) for u, v in p])
        elif kind == "pathsign":
            box(WOOD, -0.045, 0.045, -0.045, 0.045, -0.3, 1.5); box(WHITE, -0.2, 0.2, -0.07, -0.045, 1.12, 1.42, "")
        elif kind == "bin":
            post("#a3322a", 0, 0, 0.12, 0.95, 0.24, 12, 0.26); post(STEEL, 0, 0, -0.2, 0.14, 0.05, 6); post("#7d231d", 0, 0, 0.95, 1.05, 0.27, 12, 0.2)
            box(DARK, -0.15, 0.15, -0.262, -0.2, 0.7, 0.85, "")
        elif kind == "barrier":      # height barrier: two posts and one long bar, white and rusty yellow
            for q in (-3.1, 3.1): box("#d8d5c8", q - 0.07, q + 0.07, -0.07, 0.07, -0.4, 2.62, "D")
            for q in range(8): box("#d8d5c8" if q % 2 else "#b88a34", -3.1 + q * 0.775, -3.1 + (q + 1) * 0.775, -0.06, 0.06, 2.5, 2.62, "")
        elif kind == "parkboard":    # brown timber board on two posts
            for q in (-0.75, 0.75): box(WOOD, q - 0.06, q + 0.06, -0.06, 0.06, -0.4, 1.95)
            box("#5d4632", -0.7, 0.7, -0.04, 0.04, 0.85, 1.85, ""); box("#d7dcd0", -0.58, 0.58, -0.055, -0.04, 1.0, 1.55, ""); 
        elif kind == "noticeboard":  # dark green metal, arched top
            for q in (-0.5, 0.5): post("#24402f", q, 0, -0.4, 2.0, 0.04, 6)
            top = [(0.5 * math.cos(math.pi * n / 8), 1.8 + 0.28 * math.sin(math.pi * n / 8)) for n in range(9)]
            out = [(-0.5, 0.85), (0.5, 0.85)] + top
            face("#24402f", [(u, -0.05, v) for u, v in out]); face("#24402f", [(u, 0.05, v) for u, v in out[::-1]])
            for (a0, b0), (a1, b1) in zip(out, out[1:] + out[:1]): face("#24402f", [(a0, 0.05, b0), (a1, 0.05, b1), (a1, -0.05, b1), (a0, -0.05, b0)][::-1])
            box("#c9d0c4", -0.4, 0.4, -0.06, -0.05, 0.95, 1.7, "")
        elif kind == "kerb":
            box(CONC, -1.5, 1.5, -0.08, 0.08, -0.2, 0.12)
        elif kind == "pole":
            post(WOOD, 0, 0, -0.5, 8.3, 0.14, 8, 0.1); box(WOOD, -0.75, 0.75, -0.16, -0.08, 7.75, 7.87, "")
            for q in (-0.62, 0.62): post("#d9d6cc", q, -0.12, 7.87, 8.0, 0.04, 6)
        elif kind == "finger":
            finger()
        for i in range(v0, len(V)):
            u, v, w = V[i]
            V[i] = (px + u * c - v * s, py + u * s + v * c, z0 + w)


def finger():
    """Coast-path post: dark timber, a green and a white finger each way."""
    box(WOOD, -0.06, 0.06, -0.06, 0.06, -0.4, 2.25)
    for sg, z in ((1, 1.92), (-1, 1.72)):
        for key, a, b in ((GREEN, 0.06, 0.6), ("#e8e8e0", 0.6, 0.78)):
            box(key, *sorted((sg * a, sg * b)), -0.025, 0.025, z, z + 0.15, "")
        t = [(sg * 0.78, z), (sg * 0.88, z + 0.075), (sg * 0.78, z + 0.15)]
        for y, fl in ((-0.025, sg < 0), (0.025, sg > 0)):
            p = [(u, y, w) for u, w in t]
            face("#e8e8e0", p[::-1] if fl else p)


def steps():
    """Short flight down the slope with grey tube handrails. -y is seaward, z 0 the wall edge."""
    for i in range(8): box(CONC, -1.1, 1.1, -0.5 * (i + 1), -0.5 * i, -0.17 * (i + 1) - 0.6, -0.17 * i + 0.06)
    for q in (-1.05, 1.05):
        for y in (0.0, -2.0, -4.0): post(STEEL, q, y, 0.34 * y - 0.3, 0.34 * y + 0.95, 0.025, 6)
        for d in (0.9, 0.5):
            p, r = (q, 0.0, d), (q, -4.0, d - 1.36)
            for o in ((0.025, 0), (-0.025, 0)):
                f = [(p[0] + o[0], p[1], p[2] - 0.025), (r[0] + o[0], r[1], r[2] - 0.025), (r[0] + o[0], r[1], r[2] + 0.025), (p[0] + o[0], p[1], p[2] + 0.025)]
                face(STEEL, f if o[0] < 0 else f[::-1])
            face(STEEL, [(q - .025, 0.0, d + .025), (q - .025, -4.0, d - 1.335), (q + .025, -4.0, d - 1.335), (q + .025, 0.0, d + .025)])


def platform():
    """Small raised concrete platform with grey rails, and three steel hoops beside it."""
    box(CONC, -2.2, 2.2, -1.6, 1.6, -2.0, 0.75); box(CONC, -0.7, 0.7, 1.6, 2.0, -0.6, 0.5); box(CONC, -0.7, 0.7, 2.0, 2.4, -0.6, 0.25)
    for x, y in ((-2.1, -1.5), (0, -1.5), (2.1, -1.5), (-2.1, 1.5), (2.1, 1.5), (-0.8, 1.5), (0.8, 1.5)): post(STEEL, x, y, 0.7, 1.8, 0.025, 6)
    for z in (1.25, 1.77):
        for a in ((-2.1, 2.1, -1.52, -1.48), (-2.12, -2.08, -1.5, 1.5), (2.08, 2.12, -1.5, 1.5), (-2.1, -0.8, 1.48, 1.52), (0.8, 2.1, 1.48, 1.52)): box(STEEL, *a, z, z + 0.04, "")
    for i in range(3):
        x = -4.0 - i * 1.6
        for q in (-0.35, 0.35): post(STEEL, x + q, 1.6, -0.4, 0.8, 0.03, 6)
        box(STEEL, x - 0.38, x + 0.38, 1.57, 1.63, 0.77, 0.83, "")


def landsteps():
    """Three wide concrete steps from the promenade up to the grass. The survey ground behind is no higher than the
    promenade, so a low grass bank carries the top step and runs back down to it."""
    for i in range(3): box(CONC, -4.0, 4.0, 0.42 * i, 1.3, -0.5, 0.15 * (i + 1))
    t = [(-4.0, 1.25, 0.44), (4.0, 1.25, 0.44), (4.0, 1.9, 0.44), (-4.0, 1.9, 0.44)]
    face(GRASS, t)
    a, b, c, d = (-5.8, 0.02, -0.28), (5.8, 0.02, -0.28), (5.2, 3.6, -0.3), (-5.2, 3.6, -0.3)
    face(GRASS, [d, t[3], t[2], c])
    for f in ([a, (-4.0, 0.02, 0.1), t[0], t[3], d], [b, c, t[2], t[1], (4.0, 0.02, 0.1)]):
        for i in range(1, len(f) - 1): face(GRASS, [f[0], f[i], f[i + 1]])


def ramp(length, drop):
    """Low concrete ramp down the slope of the middle wall into the mud, like a small groyne, with a post at its end."""
    s = drop / length
    end = length * 0.86 + 5.0
    zt = lambda y: 0.05 if y <= 0.4 else max(0.42 - s * (y - 0.4), 0.42 - s * (length * 0.86))
    ys = [0.0, 0.4, 2.0, length * 0.86, end]
    for a, b in zip(ys, ys[1:]):
        za, zb = zt(a), zt(b)
        if a == 0.4: za = 0.05
        for x, sg in ((-1.2, 1), (1.2, -1)):
            p = [(x, -a, za - 1.6), (x, -b, zb - 1.6), (x, -b, zb), (x, -a, za)]
            face(CONC, p[::-1] if sg > 0 else p)
        face(CONC, [(-1.2, -b, zb), (1.2, -b, zb), (1.2, -a, za), (-1.2, -a, za)])
    face(CONC, [(-1.2, -end, zt(end) - 1.6), (1.2, -end, zt(end) - 1.6), (1.2, -end, zt(end)), (-1.2, -end, zt(end))])
    post(WOOD, 0.8, -end + 0.6, zt(end) - 0.5, zt(end) + 2.6, 0.11, 8, 0.09)


def stumps():
    """Rows of old timber stumps in the mud; z 0 is the water."""
    import random
    g = random.Random(11)
    for r in range(4):
        for i in range(8):
            if g.random() < 0.15: continue
            x, y, a = -12 + r * 8 + g.uniform(-.25, .25), -0.8 - i * 1.5 + g.uniform(-.2, .2), g.uniform(.09, .14)
            post(WOOD, x, y, -2.6, g.uniform(0.15, 0.6), a * 1.1, 6, a)


def rocks():
    """Twelve metres of dark rock armour."""
    import random
    from mathutils import Vector
    g = random.Random(5)
    t = (1 + 5 ** 0.5) / 2
    ico = [Vector(p).normalized() for p in ((-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1))]
    tri = ((0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1))
    for i in range(12 if FAR else 27):
        c = Vector((g.uniform(-6, 6), g.uniform(-1.7, 1.7), 0)); c.z = c.y * 0.33 + g.uniform(-0.1, 0.3)
        k = g.uniform(0.45, 0.85) * (1.4 if FAR else 1.0)
        p = [c + Vector((v.x * k * g.uniform(.8, 1.2), v.y * k * g.uniform(.7, 1.1), v.z * k * g.uniform(.6, .85))) for v in ico]
        for f in tri: face(ROCK, [tuple(p[n]) for n in f])


def wires(items, o):
    """Two sagging wires between neighbouring poles."""
    ps = [i for i in items if i[0] == "pole"]
    for p, q in zip(ps, ps[1:]):
        for off in (-0.62, 0.62):
            pt = []
            for k in range(7):
                t = k / 6
                e = [(r[1] - o[0] + math.cos(math.radians(r[4])) * off, -(r[2] - o[1]) + math.sin(math.radians(r[4])) * off, r[3] + 8.0) for r in (p, q)]
                pt.append(tuple(e[0][j] + (e[1][j] - e[0][j]) * t for j in range(3)))
                pt[-1] = (pt[-1][0], pt[-1][1], pt[-1][2] - 4 * 0.45 * t * (1 - t))
            for a, b in zip(pt, pt[1:]):
                w = 0.012
                face(DARK, [(a[0], a[1], a[2] - w), (b[0], b[1], b[2] - w), (b[0], b[1], b[2] + w), (a[0], a[1], a[2] + w)])
                face(DARK, [(a[0], a[1], a[2] + w), (b[0], b[1], b[2] + w), (b[0], b[1], b[2] - w), (a[0], a[1], a[2] - w)])


# the beach props share a few colours, so that they draw in few pieces
SAME = {"#1d1f20": DARK, "#24402f": GREEN, "#5d4632": WOOD, "#d7dcd0": WHITE, "#e8e8e0": WHITE, "#d8d5c8": WHITE, "#d9d6cc": WHITE,
        "#7d231d": "#a3322a", "#7fa08a": GREEN}


def build(name, fn, far):
    global FAR
    FAR = far
    for l in (V, FC, MT, KEYS): l.clear()
    kit.reset()
    kit._mats.clear()
    for m in list(bpy.data.materials): bpy.data.materials.remove(m)
    fn()
    if "_beach" in name:
        keys = list(dict.fromkeys(SAME.get(k, k) for k in KEYS))
        MT[:] = [keys.index(SAME.get(KEYS[i], KEYS[i])) for i in MT]
        KEYS[:] = keys
    me = bpy.data.meshes.new(name)
    me.from_pydata(V, [], FC)
    for k in KEYS: me.materials.append(kit.mat(k))
    for i, p in enumerate(me.polygons): p.material_index = MT[i]
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return kit.finish(name, preview=False)


def main():
    import json
    d = json.load(open(os.path.join(kit.HERE, P + ".json")))
    global GROUND
    GROUND = d["battery_ground"]
    o, items = d["beach_origin"], d["beach"]
    def props():
        beach(items if not FAR else [i for i in items if i[0] in ("pole", "lamp", "stone", "leafstone")], o)
        if not FAR: wires(items, o)
    out = []
    for n, fn in (("battery", battery),
                  ("shed_a", shed_a), ("shed_b", shed_b), ("beach", props), ("finger", finger), ("steps", steps), ("platform", platform), ("landsteps", landsteps), ("ramp", lambda: ramp(*d["ramp"])), ("stumps", stumps), ("rocks", rocks)):
        for far in ((False,) if n in ("finger", "steps", "platform", "landsteps", "ramp", "stumps") else (False, True)):
            out.append(build(P + "_" + n + ("_far" if far else ""), fn, far))
    return "\n".join(out) + "\nDONE\n"


try:
    log = main()
except Exception:
    log = traceback.format_exc()
open(os.path.join(kit.HERE, P + ".log"), "w", newline="\n").write(log)

