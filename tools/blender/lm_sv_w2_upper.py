# The upper part of the second quarter of Rochester High Street, corrected against a Street View survey (Dec 2026): castle side
# from the barber's to the white weatherboards, Guildhall side from the bookshop to George Lane. Street View was looked at only;
# shapes, sizes and colours are by eye and from the mapped outlines, and shop boards carry trade words. Kit: rb_common.py. The
# outlines and helpers are those of lm_roch_b.py, as are the barber's, the blue curio shop and the hairdresser's.
#
#   sx_castle  B34 B33 B32 B31 B30 B29 B28       sx_guild  B42 B12 B13       sx_upfar  both again, plain, for the distance
#
# Heights are the game's own (absolute metres), so every model is placed at y = 0.
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_w2_upper.py      (log: tools/blender/lm_sv_w2_upper.log)
import math, os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rb_common
from rb_common import Mesh, HERE

LOG = os.path.join(HERE, "lm_sv_w2_upper.log")
ORIGIN = (-1895.0, -90.0)

P, BR, SK, PL, ST, TI, SL, BD = "rb_paint", "rb_brick", "rb_stock", "rb_plaster", "rb_stone", "rb_tile", "rb_slate", "rb_board"
WHITE, CREAM, BLACK, OAK = "#ece9e0", "#ede3cb", "#17171a", "#231e1b"
GOLD, LEAD = "#cfa64a", "#4d5157"
ROOF = (P, "#4a4b4f")

FOOT = {
    "B5": [(-1936.4, -115.8), (-1932.6, -111.8), (-1921.0, -122.4), (-1924.4, -126.3)],
    "B6": [(-1924.4, -126.3), (-1928.6, -131.0), (-1940.8, -120.5), (-1936.4, -115.8)],
    "B7": [(-1933.1, -136.1), (-1944.7, -124.7), (-1940.8, -120.5), (-1928.6, -131.0)],
    "B11": [(-1900.9, -117.8), (-1896.3, -110.1), (-1880.6, -118.8), (-1885.2, -127.2), (-1888.5, -125.4)],
    "B12": [(-1879.1, -76.8), (-1874.2, -69.4), (-1872.3, -70.3), (-1854.2, -80.0), (-1856.1, -83.6), (-1862.0, -80.0), (-1864.4, -84.0)],
    "B13": [(-1872.3, -70.3), (-1863.3, -55.7), (-1859.6, -49.6), (-1840.7, -61.3), (-1841.9, -64.3), (-1838.1, -66.5), (-1840.1, -70.0),
            (-1843.0, -75.0), (-1849.2, -71.4), (-1854.2, -80.0)],
    "B28": [(-1885.3, -52.4), (-1884.6, -51.1), (-1887.6, -49.0), (-1885.4, -45.6), (-1884.5, -46.2), (-1874.3, -52.9), (-1876.9, -58.3)],
    "B29": [(-1888.1, -50.5), (-1889.3, -52.0), (-1887.3, -53.4), (-1890.8, -58.6), (-1881.0, -65.5), (-1876.9, -58.3), (-1885.3, -52.4)],
    "B30": [(-1883.3, -69.3), (-1881.0, -65.5), (-1890.8, -58.6), (-1891.5, -59.8), (-1893.1, -62.5), (-1890.4, -64.3)],
    "B31": [(-1885.6, -73.7), (-1883.7, -70.3), (-1883.3, -69.3), (-1890.4, -64.3), (-1893.1, -62.5), (-1902.0, -55.0), (-1904.7, -58.5), (-1895.7, -66.2)],
    "B32": [(-1898.4, -69.3), (-1888.1, -77.7), (-1885.6, -73.7), (-1895.7, -66.2), (-1904.7, -58.5), (-1907.2, -61.5)],
    "B33": [(-1890.5, -81.8), (-1888.1, -77.7), (-1898.4, -69.3), (-1901.3, -72.3)],
    "B34": [(-1894.4, -87.6), (-1890.5, -81.8), (-1901.3, -72.3), (-1902.6, -74.0), (-1905.2, -78.4)],
    "B35": [(-1898.1, -93.0), (-1894.4, -87.6), (-1905.2, -78.4), (-1906.2, -77.3), (-1907.1, -78.1), (-1918.9, -66.3), (-1922.3, -69.8)],
    "B36": [(-1911.3, -113.2), (-1905.7, -105.1), (-1904.4, -102.8), (-1903.3, -101.2), (-1902.0, -99.2), (-1898.1, -93.0), (-1922.3, -69.8),
            (-1927.5, -75.9), (-1916.2, -87.8), (-1918.4, -89.9), (-1920.8, -92.3), (-1926.8, -89.2), (-1933.8, -82.2), (-1938.4, -87.3),
            (-1920.8, -101.4), (-1922.9, -104.4)],
    "B38": [(-1913.6, -116.8), (-1911.3, -113.2), (-1922.9, -104.4), (-1926.5, -101.8), (-1928.6, -104.1), (-1925.7, -106.9)],
    "B39": [(-1915.8, -120.4), (-1913.6, -116.8), (-1925.7, -106.9), (-1926.0, -107.4), (-1930.4, -104.4), (-1932.1, -106.8), (-1928.9, -109.5), (-1925.6, -112.3)],
    "B40": [(-1921.0, -122.4), (-1918.4, -124.3), (-1915.8, -120.4), (-1925.6, -112.3), (-1927.6, -114.6), (-1930.9, -111.9), (-1928.9, -109.5),
            (-1932.1, -106.8), (-1934.7, -110.2), (-1932.6, -111.8)],
    "B42": [(-1868.0, -88.8), (-1838.7, -102.3), (-1831.7, -99.7), (-1864.4, -84.0), (-1879.1, -76.8), (-1882.1, -81.9)],
}


def on(m, left, right):
    m.frame(left, right)
    return m.L


def body(m, foot, surf, col, z0, z1, inset=0.3, notch=None, top=ROOF, clip=None, low=None):
    """The mapped outline as a plain block behind the front, whose own line is moved back by `inset`. notch: (u0, u1,
    depth) left open at the front. clip: keep only the first `clip` metres back from the street. low: (z, inset) a
    deeper setback below z, so the shop lobbies stay open; the party walls are carried forward beside them."""
    if low:
        body(m, foot, surf, col, z0, low[0], low[1], None, top, clip)
        m.box(surf, col, 0.01, m.L - 0.01, -low[1], -0.35, z0, low[0], "LR")
        z0 = low[0]
    if notch is None and clip is None or foot == "B36":
        if inset < 1.0 or not low:
            back_windows(m, foot, 9.6 if z1 > 12 else 8.6, z1)
    ring = []
    for p in FOOT[foot]:
        u, o = m.loc(p)
        if o > -0.35:                      # a corner on the street line
            if 0.4 < u < m.L - 0.4:
                continue
            o = -inset
        ring.append((u, o))
    if clip:
        ring = _clip(ring, -clip)
    if notch:
        n = len(ring)
        k = next(k for k in range(n) if ring[k][1] == -inset and ring[(k + 1) % n][1] == -inset)
        a, b, d = notch
        cut = [(a, -inset), (a, -d), (b, -d), (b, -inset)]
        if ring[k][0] > ring[(k + 1) % n][0]:
            cut.reverse()
        ring = ring[:k + 1] + cut + ring[k + 1:]
    m.prism(surf, col, ring, z0, z1, top)


def _inside(p, ring):
    x, y, hit = p[0], p[1], False
    for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0:
            hit = not hit
    return hit


def back_windows(m, foot, z0, z1):
    """Plain sashes on the walls behind the front that no neighbour covers (seen from the castle and the yards)."""
    ring = FOOT[foot]
    for p, q in zip(ring, ring[1:] + ring[:1]):
        if m.loc(p)[1] > -5.0 or m.loc(q)[1] > -5.0:
            continue
        d = math.dist(p, q)
        if d < 2.6:
            continue
        t = ((q[0] - p[0]) / d, (q[1] - p[1]) / d)
        nx = (t[1], -t[0])
        mid = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        if _inside((mid[0] + nx[0] * 0.2, mid[1] + nx[1] * 0.2), ring):
            nx = (-nx[0], -nx[1])
        n = max(1, int(d / 3.0))
        for k in range(n):
            a = d * (k + 0.5) / n
            c = (p[0] + t[0] * a, p[1] + t[1] * a)
            if any(_inside((c[0] + nx[0] * 0.6, c[1] + nx[1] * 0.6), r) for r in FOOT.values()):
                continue
            z = z0
            while z + 1.7 < z1:
                for hw, zz0, zz1, off, glass in ((0.55, z, z + 1.6, 0.03, False), (0.45, z + 0.12, z + 0.82, 0.045, True), (0.45, z + 0.87, z + 1.52, 0.045, True)):
                    pts = []
                    for sg, zz in ((-1, zz0), (1, zz0), (1, zz1), (-1, zz1)):
                        u, o = m.loc((c[0] + t[0] * hw * sg + nx[0] * off, c[1] + t[1] * hw * sg + nx[1] * off))
                        pts.append((u, o, zz))
                    # seen from outside, left to right: the street frame's u runs that way for a wall facing the street
                    tu, to = m.loc((c[0] + t[0], c[1] + t[1]))
                    cu, co = m.loc(c)
                    nu, no = m.loc((c[0] + nx[0], c[1] + nx[1]))
                    flip = (tu - cu) * (no - co) - (to - co) * (nu - cu) < 0
                    if flip:
                        pts = [pts[1], pts[0], pts[3], pts[2]]
                    if glass:
                        if zz0 < z + 0.5:
                            m.win += 1
                        w = float(m.win)
                        m.face(pts, "rb_glass", "#000000", [(w + 0.02, 1), (w + 0.98, 1), (w + 0.98, 0), (w + 0.02, 0)])
                    else:
                        m.face(pts, P, WHITE)
                z += 3.0


def pitch(m, quad, z, rise, surf=TI, col="#72472c", end=(BR, "#6d4f3e")):
    """A ridged roof over four map points: eaves a-b and c-d, ridge between the middles of the other two sides."""
    a, b, c, d = [m.loc(p) for p in quad]
    r0, r1 = ((a[0] + d[0]) / 2, (a[1] + d[1]) / 2), ((b[0] + c[0]) / 2, (b[1] + c[1]) / 2)
    turn = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
    for pts, s, k in (([(*a, z), (*b, z), (*r1, z + rise), (*r0, z + rise)], surf, col), ([(*c, z), (*d, z), (*r0, z + rise), (*r1, z + rise)], surf, col),
                      ([(*b, z), (*c, z), (*r1, z + rise)], end[0], end[1]), ([(*d, z), (*a, z), (*r0, z + rise)], end[0], end[1])):
        m.face(pts if turn < 0 else pts[::-1], s, k)


def _clip(ring, lim):
    """Keep the part of an outline with o >= lim."""
    out = []
    n = len(ring)
    for k in range(n):
        p, q = ring[k], ring[(k + 1) % n]
        if p[1] >= lim:
            out.append(p)
        if (p[1] >= lim) != (q[1] >= lim):
            t = (lim - p[1]) / (q[1] - p[1])
            out.append((p[0] + (q[0] - p[0]) * t, lim))
    return out


def row(n, u0, u1, z, w, h, **kw):
    """n equal windows spread between u0 and u1."""
    return [dict(u=u0 + (u1 - u0) * (k + 0.5) / n, z=z, w=w, h=h, **kw) for k in range(n)]


def studs(m, us, z0, z1, o, t=0.16, col=OAK):
    for u in us:
        m.box(P, col, u - t / 2, u + t / 2, o - 0.02, o + 0.05, z0, z1, "FLR") if not m.far else m.fq(P, col, u - t / 2, u + t / 2, z0, z1, o + 0.02)


def rail(m, u0, u1, z, o, t=0.2, col=OAK, d=0.07):
    m.box(P, col, u0, u1, o - 0.02, o + d, z - t / 2, z + t / 2, "FLRTD")


def jetty(m, L, z, back, o, col=OAK):
    """Underside of an overhanging floor, with the joist ends showing."""
    m.box(P, "#1d1917", 0, L, back, o, z - 0.12, z, "FLRD")
    if m.far:
        return
    n = int(L / 0.42)
    for k in range(n):
        u = L * (k + 0.5) / n
        m.box(P, col, u - 0.08, u + 0.08, back, o + 0.05, z - 0.26, z - 0.1, "FLRD")


# ------------------------------------------------------------------------------------ parts used by several fronts
def panel(m, p, q, z0, z1, col, nx=2, nz=0, zt=None, surf="rb_shop", t=0.05):
    """One upright glazed side between two plan points (u, o), with its frame and bars as thin plates."""
    if m.far:
        return
    m.win += 1
    k = float(m.win)
    A = lambda s, z, d=0.0: (p[0] + (q[0] - p[0]) * s + nrm[0] * d, p[1] + (q[1] - p[1]) * s + nrm[1] * d, z)
    L = math.hypot(q[0] - p[0], q[1] - p[1])
    nrm = (-(q[1] - p[1]) / L, (q[0] - p[0]) / L)
    m.face([A(0, z0), A(1, z0), A(1, z1), A(0, z1)], surf, "#000000", [(k + 0.02, 0), (k + 0.98, 0), (k + 0.98, 1), (k + 0.02, 1)])

    def strip(s0, s1, a, b, d):
        m.face([A(s0, a, d), A(s1, a, d), A(s1, b, d), A(s0, b, d)], P, col)
    w = t / L
    strip(0, w, z0, z1, 0.04)
    strip(1 - w, 1, z0, z1, 0.04)
    strip(0, 1, z0, z0 + t, 0.04)
    strip(0, 1, z1 - t, z1, 0.04)
    for i in range(1, nx + 1):
        s = i / (nx + 1)
        strip(s - 0.014 / L, s + 0.014 / L, z0, z1, 0.025)
    for i in range(1, nz + 1):
        z = z0 + (z1 - z0) * i / (nz + 1)
        strip(0, 1, z - 0.014, z + 0.014, 0.025)
    if zt:
        strip(0, 1, zt - 0.03, zt + 0.03, 0.05)


def slab(m, col, pts, z0, z1, surf="rb_paint"):
    """Upright faces along an open line of plan points, left to right, with a top."""
    for p, q in zip(pts, pts[1:]):
        m.face([(p[0], p[1], z0), (q[0], q[1], z0), (q[0], q[1], z1), (p[0], p[1], z1)], surf, col)
    if len(pts) > 2:
        m.face([(u, o, z1) for u, o in pts], surf, col)
        m.face([(u, o, z0) for u, o in reversed(pts)], surf, col)


def scroll_arm(m, u, z, reach, col="#17181a", plate=None):
    """An iron sign arm with scrolls, standing square to the wall."""
    if m.far:
        return
    m.box(P, col, u - 0.02, u + 0.02, 0, reach, z, z + 0.04, "FLRTD")
    m.box(P, col, u - 0.02, u + 0.02, 0, 0.04, z - 0.5, z + 0.6, "FLR")
    m.tube(P, col, (u, 0.03, z + 0.55), (u, reach * 0.8, z + 0.05), 0.016, n=4)
    for oc, r, up in ((0.26, 0.17, 1), (reach * 0.55, 0.12, 1), (0.3, 0.2, -1)):
        for k in range(8):
            t0, t1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8
            zc = z + up * (r + 0.03)
            m.tube(P, col, (u, oc + r * math.cos(t0), zc + r * math.sin(t0)), (u, oc + r * math.cos(t1), zc + r * math.sin(t1)), 0.013, n=3)


def coping(m, L, z, col="#8b8374"):
    m.box(P, "#4a4b4f", 0, L, -8.0, -0.25, z - 0.35, z - 0.3, "T")
    m.box(P, col, 0, L, -0.3, 0.07, z, z + 0.08, "FLRTDK")


# ------------------------------------------------------------------------------------ B34 and B33, as in lm_roch_b.py
def barber_curios(m):
    # --- B34: barber's front with gilt columns and glass bricks, iron balcony, tall windows
    L = on(m, (-1890.5, -81.8), (-1894.4, -87.6))
    col = "#66523f"
    body(m, "B34", BR, col, 7.2, 20.9)
    wins = row(3, 0.3, L - 0.3, 12.05, 1.25, 2.55, nx=2, nz=3, sill=None) + row(3, 0.3, L - 0.3, 15.75, 1.15, 1.9) + row(3, 0.3, L - 0.3, 18.6, 1.1, 1.35)
    m.wall(BR, col, 0, L, 11.6, 21.2, wins, lintel=(BR, "#7d5a44"))
    if not m.far:                                          # blank arches in the brick over the tall square-headed windows
        for x in wins[:3]:
            c, hw, zs, n = x["u"], 0.76, 14.72, 10
            ra = lambda k, g: (c - (hw + g) * math.cos(math.pi * k / n), zs + (0.5 + g) * math.sin(math.pi * k / n))
            m.face([(ra(0, 0)[0], 0.008, zs)] + [(ra(k, 0)[0], 0.008, ra(k, 0)[1]) for k in range(n, 0, -1)], BR, "#57463a")
            for k in range(n):
                p, q, r, s = ra(k, 0), ra(k + 1, 0), ra(k + 1, 0.2), ra(k, 0.2)
                m.face([(p[0], 0.045, p[1]), (q[0], 0.045, q[1]), (r[0], 0.045, r[1]), (s[0], 0.045, s[1])], BR, "#8d6750")
                m.face([(p[0], 0.0, p[1]), (q[0], 0.0, q[1]), (q[0], 0.045, q[1]), (p[0], 0.045, p[1])], BR, "#4a3a30")
    for u in (0.12, L - 0.12):
        m.box(BR, "#5b4838", u - 0.14, u + 0.14, 0, 0.09, 11.8, 21.0, "FLR")
    m.box(BR, "#5b4838", 0, L, -0.3, 0.16, 20.75, 21.0, "FTDLR")
    m.box(P, "#8b8371", 0, L, -0.3, 0.2, 21.0, 21.1, "FTDLR")
    m.roof_u(SL, "#54504d", 0, L, -12.5, -0.4, 20.9, 1.6, (BR, col))
    # fascia leaning out over the shop, balcony on top of it
    fz0, fz1 = 11.0, 11.62
    m.face([(0, 0.24, fz0), (L, 0.24, fz0), (L, 0.32, fz1), (0, 0.32, fz1)], P, "#1c1b1a")
    m.box(P, "#1c1b1a", 0, L, -0.2, 0.24, fz0, fz1, "LRD")
    m.box(P, "#141414", -0.03, L + 0.03, -0.2, 0.42, fz1, fz1 + 0.1, "FLRTD")
    if not m.far:
        m.text("BARBER", L * 0.55, 11.31, 0.36, 0.345, GOLD, 3.0)
    b0, b1, bo = 11.78, 12.75, 0.72
    m.box(P, "#1a1b1d", 0.15, L - 0.15, 0, bo, b0 - 0.07, b0, "FLRTD")
    if not m.far:
        I = "#1a1b1d"
        for z in (b1, b0 + 0.12):
            m.box(P, I, 0.15, L - 0.15, bo - 0.03, bo, z - 0.03, z, "FT")
        n = 9
        for k in range(n + 1):
            u = 0.17 + (L - 0.34) * k / n
            m.fq(P, I, u - 0.015, u + 0.015, b0, b1, bo)
            if k < n:
                v = 0.17 + (L - 0.34) * (k + 1) / n
                z2 = (b0 + 0.12 + b1) / 2
                for p0, p1 in (((u, b0 + 0.12), (v, b1)), ((v, b0 + 0.12), (u, b1)), ((u, z2), ((u + v) / 2, b1)), (((u + v) / 2, b1), (v, z2)),
                               ((v, z2), ((u + v) / 2, b0 + 0.12)), (((u + v) / 2, b0 + 0.12), (u, z2))):
                    m.line(I, p0, p1, 0.018, bo)
                    m.line(I, p1, p0, 0.018, bo)
        for u in (0.16, L - 0.16):
            for k in range(3):
                m.box(P, I, u - 0.012, u + 0.012, 0.1 + k * 0.22, 0.12 + k * 0.22, b0, b1, "LRF")
            m.box(P, I, u - 0.015, u + 0.015, 0, bo, b1 - 0.03, b1, "LRT")
    # ground floor, left to right: white column and private door, gilt columns, window under glass bricks, shop door
    G = 8.3
    m.wall(P, "#26221f", 0, L, G - 1.0, 11.0, [], o=-0.25, ends=False)
    if m.far:
        m.glass(1.9, L - 0.2, 9.0, 11.0, -0.1, True, "rb_shop")
        m.fq(P, "#e8e2d4", 0, 1.8, G - 1.0, 11.0, -0.05)
    else:
        m.box(P, "#e8e2d4", 0.15, 1.75, -0.25, -0.05, G - 1.0, 11.0, "FLR")
        m.fq(P, "#d8d2c2", 0.4, 1.35, G, 10.25, -0.045)
        fan = [(0.4, 10.3), (1.35, 10.3), (1.26, 10.58), (1.08, 10.76), (0.875, 10.82), (0.67, 10.76), (0.49, 10.58)]
        m.face([(a, -0.04, b) for a, b in fan], P, "#c88f8a")
        for u, c0 in ((0.14, "#ece8de"), (1.72, "#a8803a"), (5.05, "#a8803a"), (L - 0.16, "#a8803a")):
            m.cyl(P, c0, u, 0.04, G - 0.6, G + 0.3, 0.17, n=10)
            m.cyl(P, c0, u, 0.04, G + 0.3, 10.7, 0.12, 0.105, 10)
            if c0 != "#ece8de":                             # light and shade of gilding: bright rings and thin bright flutes
                for z in (G + 0.3, G + 1.2, 10.5):
                    m.cyl(P, "#e2c376", u, 0.04, z, z + 0.05, 0.145, n=10)
                for a in (0.35, 0.9, 1.57, 2.24, 2.79):
                    du, do = 0.123 * math.cos(a), 0.123 * math.sin(a)
                    m.box(P, "#dcbb6c", u + du - 0.012, u + du + 0.012, 0.0, 0.04 + do, G + 0.36, 10.48, "F")
            m.box(P, c0, u - 0.16, u + 0.16, -0.12, 0.2, 10.7, 10.78, "FLRTD")
            m.box(P, c0, u - 0.13, u + 0.13, -0.09, 0.17, 10.58, 10.7, "FLRD")
            m.box(P, c0, u - 0.18, u + 0.18, -0.14, 0.22, 10.78, 11.02, "FLRD")
        a, b = 1.85, 4.92
        m.box(P, "#1c2320", a, b, -0.25, 0.0, G - 1.0, 9.0, "FT")
        m.fq(P, "#2a3430", a + 0.2, b - 0.2, G + 0.12, 8.88, 0.006)
        m.glass(a, b, 9.05, 10.22, -0.1, True, "rb_shop")
        m.box(P, "#a8864a", a, b, -0.12, 0.03, 9.0, 9.07, "FTD")
        for k in range(4):
            u = a + (b - a) * k / 3
            m.box(P, "#a8864a", u - 0.03, u + 0.03, -0.1, -0.02, 9.0, 10.22, "FLR")
        m.box(P, "#23211e", a, b, -0.12, 0.0, 10.2, 10.3, "FTD")
        m.fq(P, "#8d978c", a, b, 10.3, 11.0, -0.08)                              # glass bricks
        for k in range(1, 20):
            u = a + (b - a) * k / 20
            m.fq(P, "#5d6a62", u - 0.012, u + 0.012, 10.3, 11.0, -0.075)
        for k in range(1, 5):
            z = 10.3 + 0.7 * k / 5
            m.fq(P, "#5d6a62", a, b, z - 0.012, z + 0.012, -0.075)
        a, b = 5.2, L - 0.3
        m.fq(P, "#8d978c", a, b, 10.45, 11.0, -0.24)
        m.fq(P, "#121315", a, b, G - 1.0, 10.45, -0.24)
        m.glass(a + 0.15, b - 0.15, 8.9, 10.3, -0.23, True, "rb_shop")

    # --- B33: blue shopfront under red-brown brick
    L = on(m, (-1888.1, -77.7), (-1890.5, -81.8))
    col = "#77503f"
    body(m, "B33", BR, col, 7.2, 19.8, low=(10.9, 1.0))
    m.wall(BR, col, 0, L, 11.5, 20.1, row(2, 0.45, L - 0.45, 12.15, 1.05, 2.0) + row(2, 0.45, L - 0.45, 15.3, 1.05, 1.9) + row(2, 0.45, L - 0.45, 18.0, 1.0, 1.2, nz=1),
           lintel=(BR, "#9a5238"))
    m.roof_u(TI, "#72472c", 0, L, -12.0, -0.4, 19.8, 1.5, (BR, col))
    m.box(BR, "#6a4636", 0, L, -0.3, 0.1, 19.85, 20.1, "FTDLR")
    m.shop(0, L, 8.3, 11.72, "#3f5876", [["w", 1.5], ["d", 1.0], ["a", 1.6]], fascia=0.62, text="CURIOS", tcol="#cdae68", fcol="#566a83", th=0.36, stall=0.6, cornice=0.16)
    if not m.far:                                          # goods on the step, close to the wall: baskets, cushions and a chair
        for u, r, h, c in ((0.62, 0.17, 0.32, "#a07a48"), (1.05, 0.15, 0.26, "#8a6236"), (0.86, 0.12, 0.62, "#b08a58"), (3.55, 0.17, 0.34, "#94703f"), (4.0, 0.16, 0.28, "#b08a58")):
            m.cyl(P, c, u, 0.3, 8.24, 8.24 + h, r * 0.8, r, 9, True)
            m.tube(P, ("#b8566a", "#d8c9a0", "#5a7f8c")[int(u * 10) % 3], (u, 0.3, 8.24 + h), (u, 0.3, 8.32 + h), r * 0.85, r * 0.5, 7, True)
        for du, do in ((-0.18, 0.14), (0.18, 0.14), (-0.18, 0.48), (0.18, 0.48)):
            m.box(P, "#e4ddcc", 3.0 + du - 0.02, 3.0 + du + 0.02, do - 0.02, do + 0.02, 8.2, 8.7 + (0.45 if do < 0.2 else 0), "FLR")
        m.box(P, "#e4ddcc", 2.8, 3.2, 0.12, 0.5, 8.66, 8.7, "FLRT")
        for z in (8.85, 9.0, 9.12):
            m.box(P, "#e4ddcc", 2.8, 3.2, 0.12, 0.15, z, z + 0.06, "FLRT")
    m.chimney(0.2, -4.0, 19.5, 22.0, 1.0, 0.8, "#6d4433", 4)

# ------------------------------------------------------------------------------------ B32: pale pink shop with a V-shaped lobby
def pink_shop(m):
    L = on(m, (-1885.6, -73.7), (-1888.1, -77.7))
    col, PK, SH = "#8c6c44", "#dcb6a8", "#c79c8e"
    G, zf = 8.3, 10.92
    body(m, "B32", BR, col, 7.2, 19.6, low=(zf, 1.75))
    m.wall(BR, col, 0, L, 11.6, 20.0, row(2, 0.4, L - 0.4, 12.15, 1.05, 2.05) + row(2, 0.4, L - 0.4, 15.2, 1.05, 1.8) + row(2, 0.4, L - 0.4, 17.9, 1.0, 1.0, nz=1),
           lintel=(BR, "#a07a50"))
    pitch(m, [(-1895.7, -66.2), (-1904.7, -58.5), (-1907.2, -61.5), (-1898.4, -69.3)], 19.6, 1.3)
    coping(m, L, 20.0)
    m.box(P, PK, 0, L, -0.3, 0.12, zf, 11.44, "FLRD")
    m.box(P, PK, -0.03, L + 0.03, -0.3, 0.3, 11.56, 11.7, "FLRTD")
    m.box(P, PK, 0, L, -0.3, 0.14, 11.44, 11.56, "FLR")
    m.dentils(PK, 0, L, 0.16, 0.08, 0.1, 0.14, 0.24, 11.46)
    m.box(P, LEAD, -0.03, L + 0.03, -0.2, 0.33, 11.7, 11.74, "FLRT")
    m.text("BAKERY", L / 2, 11.18, 0.3, 0.13, "#a8794f", 2.6)
    a, b, dp, back = 0.26, L - 0.26, 1.45, 0.52                    # the windows run back in a V to the door in the middle
    c = L / 2
    for u in (0.0, L - 0.26):
        m.box(P, PK, u, u + 0.26, -0.3, 0.1, 7.2, zf, "FLR")
        m.box(P, SH, u + 0.06, u + 0.2, 0.1, 0.12, 9.0, 10.6, "FLRTD")
    if m.far:
        m.glass(a, b, G + 0.6, zf, -0.4, True, "rb_shop")
        m.fq(P, "#2a2624", a, b, 7.2, G + 0.6, -0.4)
        return
    m.box(P, "#b9aea0", 0.05, L - 0.05, -dp - 0.1, 0.02, 7.2, G, "FT")
    for k in range(5):                                             # mosaic floor: a few darker lines
        m.face([(c - 0.1 - k * 0.32, -dp + k * 0.3, G + 0.01), (c + 0.1 + k * 0.32, -dp + k * 0.3, G + 0.01), (c + 0.1 + k * 0.32, -dp + 0.05 + k * 0.3, G + 0.01), (c - 0.1 - k * 0.32, -dp + 0.05 + k * 0.3, G + 0.01)], P, "#7a6a60")
    m.face([(a, 0, zf), (a, -dp - 0.1, zf), (b, -dp - 0.1, zf), (b, 0, zf)], P, "#e8cfc4")
    for p, q in (((a, -0.02), (c - back, -dp)), ((c + back, -dp), (b, -0.02))):
        slab(m, "#1b1a1b", [p, q], 7.2, G + 0.58)
        d = [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t + 0.012) for t in (0, 0.25, 0.5, 0.75, 1)]
        for p0, p1 in zip(d, d[1:]):
            m.face([(p0[0], p0[1], G + 0.3), (p1[0], p1[1], G + 0.3), (p1[0], p1[1], G + 0.315), (p0[0], p0[1], G + 0.315)], P, "#4a4648")
        slab(m, PK, [(p[0], p[1] + 0.03), (q[0], q[1] + 0.03)], G + 0.56, G + 0.66)
        panel(m, p, q, G + 0.64, zf, PK, 0, 0, t=0.07)
    m.fq(P, PK, c - back, c + back, 7.2, zf, -dp)
    m.box(P, SH, c - back, c + back, -dp, -dp + 0.05, G + 2.1, G + 2.18, "FTD")
    m.glass(c - back + 0.08, c + back - 0.08, G + 2.2, zf - 0.06, -dp + 0.02, True, "rb_shop")
    for z0, z1 in ((G + 0.12, G + 0.62),):
        m.fq(P, SH, c - 0.32, c + 0.32, z0, z1, -dp + 0.02)
    n = 14                                                         # oval glass in the door
    oval = lambda ru, rz, o: [(c + ru * math.cos(2 * math.pi * k / n), o, G + 1.38 + rz * math.sin(2 * math.pi * k / n)) for k in range(n)]
    m.face(oval(0.31, 0.58, -dp + 0.015), P, SH)
    m.win += 1
    m.face(oval(0.26, 0.52, -dp + 0.025), "rb_shop", "#000000", [(m.win + 0.5 + 0.45 * math.cos(2 * math.pi * k / n), 0.5 + 0.45 * math.sin(2 * math.pi * k / n)) for k in range(n)])
    for u in (a + 0.3, b - 0.3):                                   # round blue lights in the top corners, brass lamps over
        m.face([(u + 0.16 * math.cos(2 * math.pi * k / 10), 0.02, zf - 0.22 + 0.16 * math.sin(2 * math.pi * k / 10)) for k in range(10)], P, "#4a7fb0")
    for u in (L * 0.22, L * 0.78):
        m.tube(P, "#b8934a", (u, 0.12, 11.5), (u, 0.5, 11.55), 0.02, n=4)
        m.tube(P, "#b8934a", (u, 0.5, 11.55), (u, 0.5, 11.38), 0.03, 0.1, 6, True)
    m.box(P, "#17181a", L / 2 - 0.02, L / 2 + 0.02, 0, 0.95, 13.6, 13.64, "FLRTD")
    m.tube(P, "#17181a", (L / 2, 0.02, 14.1), (L / 2, 0.85, 13.65), 0.015, n=4)
    m.cyl(P, "#17181a", 0.06, 0.09, 8.0, 19.6, 0.05, n=6)


# ------------------------------------------------------------------------------------ B31: grey office front, private door left, shop door right
def grey_office(m):
    L = on(m, (-1883.3, -69.3), (-1885.6, -73.7))
    col, W, GY = "#9a5a42", "#e6e3dc", "#8d8d8f"
    G, zf, z1 = 8.27, 10.3, 11.05
    body(m, "B31", BR, col, 7.2, 15.2, low=(10.9, 1.0))
    m.wall(BR, col, 0, L, 10.9, 16.4, row(2, 0.4, L - 0.4, 11.75, 1.15, 1.8) + row(2, 0.4, L - 0.4, 14.3, 1.05, 1.35), lintel=(BR, "#a8644a"))
    pitch(m, [(-1893.1, -62.5), (-1902.0, -55.0), (-1904.7, -58.5), (-1895.7, -66.2)], 15.2, 1.5)
    coping(m, L, 16.4)
    m.box(P, GY, 0, L, -0.2, 0.12, zf, 10.91, "FLRD")
    m.box(P, W, -0.04, L + 0.04, -0.2, 0.27, 10.91, z1, "FLRTD")
    m.text("ACCOUNTANTS", L / 2, 10.6, 0.3, 0.125, "#f4f2ec", 3.4)
    if m.far:
        m.glass(1.2, L - 0.3, G + 0.6, zf, 0.02, True, "rb_shop")
        m.fq(P, W, 0, 1.2, G - 1, zf, 0.03)
        m.fq(P, GY, 1.2, L, G - 1, G + 0.6, 0.03)
    else:
        for u in (0.0, 1.22, L - 0.2):
            m.box(P, W, u, u + 0.2, -0.3, 0.09, G - 1, zf, "FLR")
            m.box(P, W, u - 0.02, u + 0.22, 0, 0.14, zf - 0.16, zf, "FLRD")
        # private door
        m.fq(P, W, 0.2, 1.22, G - 1, zf, -0.12)
        m.fq(P, "#dcd8ce", 0.32, 1.1, G, G + 1.98, -0.1)
        for r0, r1 in ((0.2, 0.8), (1.0, 1.8)):
            for u in (0.4, 0.75):
                m.fq(P, "#cfcabe", u, u + 0.27, G + r0, G + r1, -0.09)
        # the wide window, then the splayed recess with its glazed door
        a, b, r = 1.42, 3.35, 0.75
        m.box(P, GY, a, b, -0.12, 0.04, G - 1, G + 0.62, "FTR")
        m.fq(P, "#7a7a7c", a + 0.14, b - 0.14, G + 0.12, G + 0.5, 0.045)
        panel(m, (a, -0.02), (b, -0.02), G + 0.62, zf, W, 1, 0, None, t=0.07)
        panel(m, (b, -0.02), (b + 0.35, -r), G + 0.62, zf, W, 0, 0, None, t=0.06)
        m.face([(b, -0.02, G - 1), (b + 0.35, -r, G - 1), (b + 0.35, -r, G + 0.62), (b, -0.02, G + 0.62)], P, GY)
        c, e = b + 0.35, L - 0.2
        m.fq(P, W, c, e, G - 1, zf, -r)
        m.glass(c + 0.12, e - 0.12, G + 0.3, G + 1.98, -r + 0.02, True, "rb_shop")
        m.glass(c + 0.1, e - 0.1, G + 2.05, zf - 0.05, -r + 0.02, False, "rb_shop")
        m.face([(e, -r, G - 1), (e, 0, G - 1), (e, 0, zf), (e, -r, zf)], P, W)
        m.face([(b, 0, zf), (b, -r, zf), (e, -r, zf), (e, 0, zf)], P, W)
        m.box(P, "#a29c90", b, e, -r, 0.05, G - 1, G + 0.02, "FT")
    scroll_arm(m, L - 0.35, 13.3, 1.25)
    m.hang(L - 0.35, 12.75, 0.75, 0.75, GY, "ACCOUNTS", "#f4f2ec", th=0.11, arm=1.2)
    m.chimney(0.1, -4.0, 15.6, 18.0, 1.1, 0.8, "#7a4636", 4)


# ------------------------------------------------------------------------------------ B30, as in lm_roch_b.py but with a plain parapet
def hairdresser(m):
    # --- B30: cream painted brick over a black hairdresser's front
    L = on(m, (-1881.0, -65.5), (-1883.3, -69.3))
    col = "#ffd8b6"
    body(m, "B30", BR, "#7f5b47", 7.2, 15.6, low=(10.4, 1.0))
    m.wall(PL, col, 0, L, 11.0, 16.7, row(2, 0.3, L - 0.3, 11.65, 1.0, 1.85, nx=2, nz=2) + row(2, 0.3, L - 0.3, 14.35, 1.0, 1.5))
    m.box(PL, "#d8cbad", 0, L, -0.3, 0.12, 16.5, 16.7, "FTDLR")
    coping(m, L, 16.7, "#d8cbad")
    m.shop(0, L, 8.15, 11.05, "#1d1d1f", [["w", 2.7], ["d", 1.0]], fascia=0.55, text="HAIRDRESSER", tcol="#d9d2bf", th=0.24, stall=0.5, transom=0.0, cornice=0.16, scol="#d9ceb0")
    if not m.far:                                          # scrolled iron bracket, its sign gone
        u = L - 0.35
        I = "#17181a"
        m.box(P, I, u - 0.02, u + 0.02, 0, 1.45, 12.85, 12.89, "FLRTD")
        m.box(P, I, u - 0.02, u + 0.02, 0, 0.04, 12.6, 13.75, "FLR")
        q = [(0.02, 13.55), (0.35, 13.5), (0.8, 13.25), (1.4, 12.9)]
        for p0, p1 in zip(q, q[1:]):
            m.tube(P, I, (u, p0[0], p0[1]), (u, p1[0], p1[1]), 0.018, n=4)
        for oc, r in ((0.3, 0.2), (0.7, 0.14), (1.0, 0.09)):
            for k in range(8):
                t0, t1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8
                m.tube(P, I, (u, oc + r * math.cos(t0), 12.9 + r + r * math.sin(t0)), (u, oc + r * math.cos(t1), 12.9 + r + r * math.sin(t1)), 0.014, n=3)
        m.box(P, I, u - 0.035, u + 0.035, 0.35, 1.4, 12.62, 12.7)


# ------------------------------------------------------------------------------------ B29: timber house, its few posts uneven and leaning
def timber_house2(m):
    L = on(m, (-1876.9, -58.3), (-1881.0, -65.5))           # 8.29 m
    buff, G, OK = "#efd2b8", 8.08, "#6d5846"
    body(m, "B29", BR, "#7a5540", 7.0, 12.9, inset=0.75, low=(10.4, 1.4))
    o, J, E = 0.14, 10.5, 13.35
    m.wall(PL, buff, 0, L, J, E, [], o=o, thick=1.0)
    posts = ((0.1, 0.12, 0.19), (0.82, 0.76, 0.14), (2.6, 2.7, 0.16), (4.4, 4.46, 0.2), (6.02, 5.96, 0.15), (7.72, 7.78, 0.14), (L - 0.1, L - 0.12, 0.19))
    for a, b, t in posts:
        m.bar(P, OK, (a, J), (b, E), t, o - 0.02, o + 0.05)
    for a, b, z0, z1 in ((0.1, 0.8, 11.62, 11.55), (2.05, 2.62, 11.5, 11.56), (6.0, 6.3, 11.66, 11.6)):      # short pieces of mid rail
        m.bar(P, OK, (a, z0), (b, z1), 0.12, o - 0.02, o + 0.045)
    m.bar(P, OK, (0, J + 0.1), (L, J + 0.12), 0.2, o - 0.02, o + 0.07)
    m.bar(P, "#4a3a2e", (0, E - 0.1), (L, E - 0.1), 0.18, o - 0.02, o + 0.06)
    for u in (1.42, 3.55, 5.22, 6.88):                    # FOUR small dark casements, the middle two close together
        a, b, c, d = u - 0.48, u + 0.48, 11.85, 12.85
        if m.far:
            m.glass(a, b, c, d, o + 0.06)
            continue
        m.sash(dict(kind="lead", nx=1, frame="#4b3b30", ft=0.07), a, b, c, d, o + 0.03)
        m.box(P, "#77716a", a - 0.06, b + 0.06, o, o + 0.27, c - 0.27, c - 0.05, "FLRTD")          # plain grey wooden box, nothing in it
        m.box(P, "#4e4a45", a - 0.03, b + 0.03, o + 0.03, o + 0.24, c - 0.05, c - 0.045, "T")
        for q in (a + 0.12, b - 0.12):
            m.box(P, "#5c5750", q - 0.03, q + 0.03, o, o + 0.2, c - 0.36, c - 0.27, "FLRD")
    jetty(m, L, J, -0.8, o, OK)
    if not m.far:                                          # joist ends under the jetty
        m.dentils("#4a3a2e", 0, L, 0.4, 0.13, 0.16, o - 0.1, o + 0.12, J - 0.14)
    m.box(P, "#3a2e26", -0.1, L + 0.1, o - 0.2, o + 0.36, E + 0.02, E + 0.3, "FLRTD")
    for a, b, A in ((0.0, 4.0, 16.55), (4.0, L, 16.8)):      # two steep gables of nearly equal size, a little behind the eaves board
        w, z = b - a, E + 0.3
        m.plate(PL, buff, [(a, z), (b, z), ((a + b) / 2, A)], o - 0.5, o - 0.25, False)
        k = (A - z) / (w / 2)
        x = 0.16
        m.bar(P, OK, (a - x, z - x * k), ((a + b) / 2, A), 0.17, o - 0.5, o - 0.02)
        m.bar(P, OK, ((a + b) / 2, A), (b + x, z - x * k), 0.17, o - 0.5, o - 0.02)
        uc = (a + b) / 2
        if not m.far:
            m.sash(dict(kind="lead", nx=0, frame=OK), uc - 0.34, uc + 0.34, z + 0.75, z + 1.55, o - 0.24)
        m.roof_o(TI, "#8f6c4e", a, b, -7.5, o - 0.12, z, A - z, over=0.18, back=(PL, buff))
    m.box(BD, "#2a2a28", L, L + 0.06, -4.5, o, J - 0.1, E + 0.35, "FR")
    m.box(BD, "#2a2a28", -0.06, 0, -4.5, o, J - 0.1, E + 0.35, "FL")
    m.shop(0, L, G, J - 0.12, "#a9b48e", [["w", 1.1], ["w", 2.7], ["d", 1.05], ["w", 1.9]], fascia=0.34, o=-0.55, cornice=0.08, stall=0.55, transom=0.5, scol="#a9b48e")
    if not m.far:
        m.text("TEA ROOM", 3.07, 9.12, 0.24, -0.645, "#e9dfc6", 1.7)      # on the glass: over the shop the jetty would cut it
        m.cyl(P, "#17181a", L - 0.06, o + 0.32, J - 0.1, E + 0.1, 0.05, n=6)
        m.tube(P, "#17181a", (L - 0.06, o + 0.32, J - 0.1), (L - 0.1, -0.4, 10.0), 0.05, n=6)
        m.cyl(P, "#17181a", L - 0.1, -0.4, 7.6, 10.0, 0.05, n=6)
    m.chimney(L * 0.47, -6.8, 15.0, 18.0, 1.3, 0.8, "#7a4a38", 3)


# ------------------------------------------------------------------------------------ B28: white weatherboards, nothing above the cornice
def weatherboard2(m):
    L = on(m, (-1874.3, -52.9), (-1876.9, -58.3))
    white, SG = "#f0eee7", "#a9b48e"
    body(m, "B28", BR, "#7d5642", 7.0, 16.6, inset=0.45, low=(10.3, 1.0))
    a, b = row(3, 0.2, L - 0.2, 11.95, 1.0, 1.75), row(3, 0.2, L - 0.2, 14.5, 1.0, 1.6)
    m.wall(BD, white, 0, L, 10.7, 16.7, a + b, rev=0.06)
    if not m.far:
        for k in range(26):
            z = 10.95 + k * 0.22
            gaps = [(x["u"] - 0.55, x["u"] + 0.55) for x in a] if 11.82 < z < 13.72 or 14.38 < z < 16.12 else []
            x = 0.0
            for p, q in gaps + [(L, L)]:
                m.fq(P, "#c3c4bf", x, p, z, z + 0.022, 0.008)
                x = q
    for u in (0.08, L - 0.08):
        m.box(P, white, u - 0.09, u + 0.09, 0, 0.05, 10.7, 16.6, "FLR")
    m.box(P, white, 0, L, 0, 0.22, 16.55, 16.72, "FD")
    m.dentils(white, 0, L, 0.26, 0.13, 0.13, 0, 0.36, 16.72)
    m.box(P, white, -0.12, L + 0.12, -0.5, 0.46, 16.85, 17.1, "FLRTDK")
    # deep sage fascia, leaning out toward its top, right across
    zf = 10.15
    m.shop(0, L, 8.0, 10.95, SG, [["w", 2.0], ["d", 1.3], ["w", 2.0]], fascia=0.66, stall=0.5, transom=0.0)
    m.face([(-0.03, 0.2, zf), (L + 0.03, 0.2, zf), (L + 0.03, 0.52, 10.98), (-0.03, 0.52, 10.98)], P, SG)
    m.face([(-0.03, 0.52, 10.98), (L + 0.03, 0.52, 10.98), (L + 0.03, -0.02, 11.1), (-0.03, -0.02, 11.1)], P, "#8f9a76")
    m.face([(-0.03, 0, zf), (L + 0.03, 0, zf), (L + 0.03, 0.2, zf), (-0.03, 0.2, zf)], P, "#8f9a76")
    for u, sg in ((-0.03, -1), (L + 0.03, 1)):
        q = [(u, 0, zf), (u, 0.2, zf), (u, 0.52, 10.98), (u, 0, 11.08)]
        m.face(q if sg < 0 else q[::-1], P, SG)
    if not m.far:                                          # gilt word lying on the slope, and a string of small bulbs under it
        k = (0.52 - 0.2) / (10.98 - zf)
        t0 = len(m.f)
        A = m.a, m.r, m.i
        m.text("TEAS & CAKES", L / 2, 10.57, 0.34, 0.0, "#d8b45a", L * 0.72)
        for i in range(t0, len(m.f)):
            pts, sf, cl, uv = m.f[i]
            out = []
            for x, y, z in pts:
                d = 0.215 + (z - zf) * k
                out.append((x - m.i[0] * d, y + m.i[1] * d, z))
            m.f[i] = (out, sf, cl, uv)
        for i in range(13):
            u = 0.2 + (L - 0.4) * i / 12
            z = zf - 0.1 - 0.07 * math.sin(math.pi * (i % 4) / 4)
            m.tube(P, "#f2dfa8", (u, 0.24, z), (u, 0.24, z - 0.08), 0.03, 0.02, 4, True)
        m.cyl(P, "#17181a", L - 0.03, 0.1, 7.6, 16.5, 0.05, n=6)


# ------------------------------------------------------------------------------------ B42 bookshop: two bays over an olive-green front
def bookshop2(m):
    L = on(m, (-1882.1, -81.9), (-1879.1, -76.8))
    col, OL, YE, CW = "#94604b", "#5b6238", "#d6a93c", "#f0e3b4"
    body(m, "B42", BR, col, 5.2, 12.4, low=(10.8, 1.95))
    m.wall(BR, col, 0, L, 11.5, 17.0, row(2, 0.5, L - 0.5, 12.3, 1.2, 2.0, sill="#2c2e30") + row(2, 0.5, L - 0.5, 15.15, 1.15, 1.35, sill="#2c2e30"), lintel=(BR, "#a4583e"))
    if not m.far:                                          # darker patches in the brick
        for u0, u1, z0, z1 in ((0.2, 0.75, 13.0, 14.2), (2.6, 3.3, 14.6, 15.0), (4.9, 5.6, 12.0, 12.9), (2.7, 3.2, 12.4, 13.3)):
            m.fq(BR, "#84523f", u0, u1, z0, z1, 0.004)
    m.box(BR, col, 0, L, -9.0, -0.3, 12.0, 17.0, "LRK")
    pitch(m, [(-1868.0, -88.8), (-1838.7, -102.3), (-1831.7, -99.7), (-1864.4, -84.0)], 12.4, 1.9, SL, "#4e5157")
    coping(m, L, 17.0)
    G, zf = 8.3, 10.78
    m.box(P, OL, 0, L, -0.3, 0.14, zf + 0.08, 11.44, "FLRD")
    for z in (zf, 11.44):
        m.box(P, YE, -0.02, L + 0.02, -0.3, 0.2, z, z + 0.08, "FLRTD")
    m.box(P, LEAD, -0.02, L + 0.02, -0.2, 0.22, 11.52, 11.56, "FLRT")
    m.text("BOOKS", L * 0.36, 11.13, 0.38, 0.145, CW, 1.9)
    m.text("OLD & NEW", L * 0.74, 11.13, 0.24, 0.145, YE, 1.8)
    for u in (0.0, L - 0.24):
        m.box(P, CW, u, u + 0.24, -0.3, 0.16, G - 1.4, zf, "FLR")
        m.box(P, YE, u + 0.05, u + 0.09, 0.16, 0.17, G + 0.7, zf - 0.1, "F")
        m.box(P, YE, u + 0.15, u + 0.19, 0.16, 0.17, G + 0.7, zf - 0.1, "F")
        m.box(P, OL, u - 0.02, u + 0.26, 0, 0.2, G - 1.4, G + 0.5, "FLRT")
    a, b, d0, d1 = 0.24, 3.4, 3.4, 4.45                     # bowed window, set-back door, narrow window
    if m.far:
        m.glass(a, L - 0.24, G + 0.65, zf, 0.05, True, "rb_shop")
        m.fq(P, OL, a, L - 0.24, G - 1.4, G + 0.65, 0.1)
    else:
        n, out = 6, 0.42
        c, hw = (a + b) / 2, (b - a) / 2
        pts = [(c - hw * math.cos(math.pi * k / n), out * math.sin(math.pi * k / n)) for k in range(n + 1)]
        slab(m, OL, pts, G - 1.4, G + 0.62)
        slab(m, YE, [(u, o + 0.03) for u, o in pts], G + 0.62, G + 0.69)
        for p, q in zip(pts, pts[1:]):
            panel(m, p, q, G + 0.69, zf, CW, 0, 3, None, t=0.04)
        m.face([(u, o, zf - 0.002) for u, o in reversed(pts)], P, CW)
        r = -1.75
        m.box(P, "#9a9080", d0, d1, r, 0.05, G - 1.4, G + 0.02, "FT")
        for u, s in ((d0 + 0.012, 1), (d1 - 0.012, -1)):    # the lobby's sides are show windows too
            q = [(u, -0.12, G + 0.69), (u, r + 0.12, G + 0.69), (u, r + 0.12, zf - 0.12), (u, -0.12, zf - 0.12)]
            m.win += 1
            k = float(m.win)
            uv = [(k + 0.02, 0), (k + 0.98, 0), (k + 0.98, 1), (k + 0.02, 1)]
            m.face(q if s > 0 else q[::-1], "rb_shop", "#000000", uv if s > 0 else uv[::-1])
            for j in (1, 2):
                z = G + 0.69 + (zf - G - 0.81) * j / 3
                q = [(u + 0.012 * s, -0.12, z - 0.02), (u + 0.012 * s, r + 0.12, z - 0.02), (u + 0.012 * s, r + 0.12, z + 0.02), (u + 0.012 * s, -0.12, z + 0.02)]
                m.face(q if s > 0 else q[::-1], P, CW)
        for u, f in ((d0, 1), (d1, -1)):
            q = [(u, 0, G - 1), (u, r, G - 1), (u, r, zf), (u, 0, zf)]
            m.face(q if f > 0 else q[::-1], P, CW)
        m.face([(d0, 0, zf), (d0, r, zf), (d1, r, zf), (d1, 0, zf)], P, CW)
        m.fq(P, OL, d0, d1, G - 1, zf, r)
        m.glass(d0 + 0.15, d1 - 0.15, G + 0.75, G + 1.95, r + 0.02, True, "rb_shop")
        m.glass(d0 + 0.1, d1 - 0.1, G + 2.08, zf - 0.06, r + 0.02, False, "rb_shop")
        e = L - 0.24
        m.box(P, OL, d1, e, -0.1, 0.06, G - 1.4, G + 0.62, "FLT")
        m.box(P, YE, d1, e, -0.1, 0.09, G + 0.62, G + 0.69, "FT")
        panel(m, (d1, 0.0), (e, 0.0), G + 0.69, zf, CW, 1, 3, None, t=0.06)
    scroll_arm(m, 2.95, 13.55, 1.5)
    m.hang(2.95, 13.0, 1.2, 0.78, "#efe8d2", "BOOKS", "#5b6238", oval=True, th=0.24, arm=1.45)
    m.cyl(P, "#17181a", 0.08, 0.09, 8.0, 16.7, 0.05, n=6)
    m.cyl(P, "#17181a", L - 0.08, 0.09, 8.0, 16.7, 0.05, n=6)


# ------------------------------------------------------------------------------------ B12: columned front, with its great round sign
def columns2(m):
    # --- B12: brown brick over a black colonnade; the shop glass stands back behind a fat Tuscan column
    L = on(m, (-1879.1, -76.8), (-1874.2, -69.4))
    col, K = "#8c6a50", "#1d2122"
    body(m, "B12", BR, col, 6.4, 14.4, inset=1.5)
    m.box(BR, col, 0, L, -9.0, -0.3, 11.5, 17.2, "LRK")
    st = "#cdb98e"
    m.wall(BR, col, 0, L, 12.35, 17.2, row(4, 0.3, L - 0.3, 12.95, 1.0, 1.85, frame="#ead79c") + row(4, 0.3, L - 0.3, 15.5, 1.0, 1.2, frame="#ead79c", nz=1), lintel=(BR, "#9a6a4e"))
    m.box(BR, "#7c5b44", 0, L, 0, 0.12, 16.7, 16.9, "FD")
    m.dentils("#8c6a50", 0, L, 0.34, 0.16, 0.16, 0, 0.2, 16.9, BR)
    m.box(BR, "#7c5b44", -0.02, L + 0.02, -0.3, 0.26, 17.06, 17.26, "FTDLR")
    m.box(P, "#4a4b4f", 0, L, -9.0, -0.3, 17.1, 17.15, "T")
    m.box(PL, "#ece8dc", 0, L, -0.3, 0.12, 11.9, 12.4, "FTLR")
    m.roof_u(SL, "#4e5157", 0.2, L - 0.2, -17.0, -9.0, 14.4, 1.7, (BR, col))
    # entablature
    m.box(P, K, 0, L, -0.35, 0.05, 11.0, 11.25, "FLRD")
    m.box(P, K, 0, L, -0.35, 0.0, 11.25, 11.72, "FLR")
    m.dentils(K, 0, L, 0.34, 0.15, 0.4, 0, 0.09, 11.3)
    m.box(P, "#26292a", -0.05, L + 0.05, -0.3, 0.62, 11.72, 11.92, "FLRTD")
    m.box(P, "#1a1d1e", 0, L, -1.5, -0.3, 11.0, 11.1, "D")
    G = 8.22
    m.box(P, "#a9a596", 0, L, -1.5, 0.1, 7.0, G + 0.1, "FLRT")
    for a, b in ((0, 0.6), (L - 0.6, L)):
        m.box(P, K, a, b, -1.5, 0.0, 7.2, 11.0, "FLR")
        m.box(P, K, a - 0.02, b + 0.02, -0.4, 0.08, 7.2, G + 0.55, "FLRT")
        m.box(P, K, a - 0.02, b + 0.02, -0.4, 0.1, 10.75, 11.0, "FLRD")
    for u in ((2.5,) if m.far else (2.5,)):
        m.box(P, K, u - 0.36, u + 0.36, -0.66, 0.06, G - 0.4, G + 0.32, "FLRTK")
        m.cyl(P, K, u, -0.3, G + 0.32, G + 0.42, 0.34, 0.3, 14)
        m.cyl(P, K, u, -0.3, G + 0.42, 10.62, 0.27, 0.225, 20)
        m.cyl(P, K, u, -0.3, 10.62, 10.76, 0.23, 0.33, 14)
        m.box(P, K, u - 0.36, u + 0.36, -0.66, 0.06, 10.76, 11.02, "FLRDK")
    g = -1.35
    m.fq(P, K, 0.6, L - 0.6, 7.2, 8.75, g + 0.03)
    m.glass(0.6, L - 0.6, 8.75, 11.0, g, True, "rb_shop")
    if not m.far:
        for k in range(6):
            u = 0.6 + (L - 1.2) * k / 5
            m.box(P, K, u - 0.05, u + 0.05, g, g + 0.08, 8.3, 11.0, "FLR")
        m.box(P, K, 0.6, L - 0.6, g, g + 0.07, 10.2, 10.3, "FTD")
        m.box(P, K, 0.6, L - 0.6, g, g + 0.1, 8.72, 8.8, "FTD")
        m.text("TRATTORIA", 6.3, 11.48, 0.3, 0.1, "#e6dcc2", 2.4)
    m.chimney(0.4, -5.0, 17.5, 20.4, 0.9, 0.9, "#7a5540", 3)
    if not m.far:
        # big round openwork sign on a long rising scrolled bracket, and a white S-shaped tie plate
        u, I = L * 0.5, "#17181a"
        m.tube(P, I, (u, 0.02, 13.0), (u, 2.3, 14.5), 0.03, n=5)
        m.tube(P, I, (u, 0.02, 14.4), (u, 2.3, 14.5), 0.025, n=5)
        for oc, zc, r in ((0.35, 13.75, 0.3), (0.95, 14.0, 0.24), (1.4, 14.2, 0.14)):
            for k in range(12):
                t0, t1 = 2 * math.pi * k / 12, 2 * math.pi * (k + 1) / 12
                m.tube(P, I, (u, oc + r * math.cos(t0), zc + r * math.sin(t0)), (u, oc + r * math.cos(t1), zc + r * math.sin(t1)), 0.012, n=3)
        oc, zc, R = 1.95, 13.75, 0.62
        for sg in (-1, 1):                                   # a solid lettered disc with cream rings
            for r, off, c0 in ((R, 0.02, "#e6dcc2"), (R - 0.05, 0.026, "#252a26"), (R - 0.15, 0.03, "#e6dcc2"), (R - 0.18, 0.034, "#30382f")):
                q = [(u + sg * off, oc + r * math.cos(2 * math.pi * k / 20), zc + r * math.sin(2 * math.pi * k / 20)) for k in range(20)]
                m.face(q if sg < 0 else q[::-1], P, c0)
            for w, dz, h in (("TRATTORIA", 0.0, 0.17), ("PASTA", 0.24, 0.1), ("VINO", -0.24, 0.1)):
                m.text(w, u + sg * 0.042, zc + dz, h, oc, "#efe6cc", 0.82 if dz == 0 else 0.45, side="L" if sg < 0 else "R")
        for r, t in ((R, 0.024),):
            for k in range(16):
                t0, t1 = 2 * math.pi * k / 16, 2 * math.pi * (k + 1) / 16
                m.tube(P, I if r == R else GOLD, (u, oc + r * math.cos(t0), zc + r * math.sin(t0)), (u, oc + r * math.cos(t1), zc + r * math.sin(t1)), t, n=4)
        q = [(-0.12, 0.3), (0.06, 0.36), (0.15, 0.22), (0.05, 0.06), (-0.05, -0.06), (-0.15, -0.22), (-0.06, -0.36), (0.12, -0.3)]
        for p0, p1 in zip(q, q[1:]):
            m.line("#efece2", (L * 0.86 + p0[0], 14.95 + p0[1]), (L * 0.86 + p1[0], 14.95 + p1[1]), 0.07, 0.03)


# ------------------------------------------------------------------------------------ B13: the 1928 range, four bays, pediment over the second
def range_1928(m):
    L = on(m, (-1872.3, -70.3), (-1859.6, -49.6))
    col, col2, trim = "#875642", "#94614b", "#bfae90"
    body(m, "B13", BR, col, 6.0, 16.4, low=(11.6, 1.0))             # its side and back walls reach the roof's foot
    E, B = 16.1, L / 4
    wins = []
    mids = [B * (k + 0.5) for k in range(4)]
    for c in mids:
        wins += [dict(u=c + d, z=12.75, w=w, h=2.6, nx=nx, nz=3, frame=WHITE, sill="#d8cdb0") for d, w, nx in ((-1.68, 0.95, 1), (0, 1.45, 3), (1.68, 0.95, 1))]
    m.wall(BR, col, 0, L, 12.0, E, wins, lintel=(BR, "#a85f45"))
    for c in mids:
        if not m.far:
            for d in (-1.68, 0, 1.68):
                m.plate(P, trim, [(c + d - 0.1, 15.33), (c + d + 0.1, 15.33), (c + d + 0.16, 15.76), (c + d - 0.16, 15.76)], 0, 0.1)
        m.box(ST, "#cdbb90", c - 0.72, c + 0.72, 0, 0.12, 12.14, 12.62, "FLRTD")               # carved apron
        if not m.far:
            for d in (-0.45, -0.15, 0.15, 0.45):
                m.tube(ST, "#d8c79c", (c + d, 0.12, 12.38), (c + d, 0.2, 12.38), 0.14, 0.05, 8, True)
    for k in range(5):                                                                         # rusticated brick pilasters
        u = min(max(k * B, 0.32), L - 0.32)
        m.box(BR, col2, u - 0.28, u + 0.28, 0, 0.08, 12.1, E, "FLR")
        if not m.far:
            for j in range(9):
                m.box(BR, col2, u - 0.3, u + 0.3, 0.08, 0.15, 12.12 + j * 0.44, 12.12 + j * 0.44 + 0.36, "FLRTD")
    m.box(P, trim, 0, L, 0, 0.2, E - 0.25, E, "FD")
    m.dentils(trim, 0, L, 0.5, 0.2, 0.2, 0, 0.46, E)
    m.box(P, trim, -0.05, L + 0.05, -0.3, 0.5, E + 0.2, E + 0.36, "FTDLR")
    m.box(BR, col, 0, L, -0.35, 0.0, E + 0.3, E + 0.42, "LRK")
    m.box(BR, col, L - 0.35, L, -10.0, -0.3, E + 0.25, E + 0.55, "LR")       # low parapet along George Lane, the roof behind it
    m.box(P, "#a89a80", L - 0.4, L + 0.05, -10.0, -0.3, E + 0.55, E + 0.63, "FLRT")
    m.box(P, trim, -0.03, L + 0.03, -0.3, 0.4, E + 0.36, E + 0.425, "FTLR")
    z0, z1 = E + 0.42, E + 1.32                                                               # parapet with short baluster panels
    for a, b in ((0.0, B - 0.1), (2 * B + 0.1, L)):
        m.box(BR, col, a, b, -0.35, 0.02, z0, z1, "FLRTK")
        m.box(P, trim, a - 0.02, b + 0.04, -0.4, 0.12, z1, z1 + 0.14, "FLRTDK")
        n = max(1, int(round((b - a) / B)))
        for k in range(n):
            c = a + (b - a) * (k + 0.5) / n
            m.fq(P, "#8f7f63", c - 1.05, c + 1.05, z0 + 0.12, z1 - 0.1, 0.024)
            if not m.far:
                for j in range(9):
                    m.cyl(P, trim, c - 0.94 + j * 0.235, 0.06, z0 + 0.12, z1 - 0.1, 0.07, 0.05, 5)
                m.box(P, trim, c - 1.1, c + 1.1, 0, 0.13, z0 + 0.02, z0 + 0.12, "FT")
    a, b, c, zp, Ap = B - 0.15, 2 * B + 0.15, 1.5 * B, E + 0.42, E + 2.5
    m.plate(BR, col, [(a, zp), (b, zp), (c, Ap - 0.1)], -0.3, 0.05, False)
    for p0, p1 in (((a - 0.25, zp + 0.02), (c, Ap)), ((c, Ap), (b + 0.25, zp + 0.02))):
        m.bar(P, trim, p0, p1, 0.22, -0.3, 0.56)
        if not m.far:
            for k in range(7):
                t = (k + 0.6) / 7
                u, z = p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t - 0.22
                m.box(P, trim, u - 0.1, u + 0.1, 0, 0.46, z - 0.09, z + 0.09, "FLRD")
    m.roof_o(SL, "#54504d", a, b, -8.0, 0.45, zp, Ap - zp + 0.1, over=0.1, back=(BR, col))
    if not m.far:                                          # carved shield in a wreath
        m.plate(ST, "#e0d2ac", [(c - 0.34, zp + 1.35), (c - 0.34, zp + 0.85), (c, zp + 0.45), (c + 0.34, zp + 0.85), (c + 0.34, zp + 1.35)], 0.05, 0.16)
        m.box(P, "#b9a577", c - 0.02, c + 0.02, 0.16, 0.18, zp + 0.55, zp + 1.33, "F")
        m.box(P, "#b9a577", c - 0.32, c + 0.32, 0.16, 0.18, zp + 0.98, zp + 1.02, "F")
        for sg in (-1, 1):
            q = [(c + sg * 0.45, zp + 1.3), (c + sg * 0.6, zp + 0.8), (c + sg * 0.95, zp + 0.42), (c + sg * 1.6, zp + 0.34)]
            for p0, p1 in zip(q, q[1:]):
                m.tube(ST, "#d8c79c", (p0[0], 0.09, p0[1]), (p1[0], 0.09, p1[1]), 0.1, 0.07, 6)
    m.cyl(P, "#efece4", c, -0.4, Ap - 0.2, Ap + 3.6, 0.05, 0.035, 6)                           # flagpole
    m.roof_u(SL, "#4e5157", 0.4, L - 0.4, -10.0, -0.6, E + 0.3, 1.5, None, 0.0, 4.5)      # hipped: no loose gable end over the lane
    m.chimney(0.6, -5.0, 17.0, 19.4, 1.3, 0.8, "#6d5442", 4)
    m.chimney(L - 0.6, -5.0, 17.0, 19.4, 0.9, 1.6, "#7a5540", 5)
    # one white shopfront in four units
    w, zc, IR, GR = "#edeae2", 12.1, "#4a5648", "#1f2122"
    m.box(P, w, 0, L, -0.3, 0.16, 11.3, 11.92, "FLRD")
    m.box(P, w, -0.03, L + 0.03, -0.3, 0.38, 11.92, zc, "FLRTD")
    m.box(P, w, 0, L, 0.16, 0.2, 11.34, 11.42, "FTD")
    if not m.far:
        for k, wd in enumerate(("FURNITURE", "HOMEWARES", "BOOKS", "PROVISIONS")):
            m.text(wd, B * (k + 0.5), 11.64, 0.3, 0.19, "#6c7078" if k < 3 else "#4d6f92", 3.4)
    for k in range(5):
        u = min(max(k * B, 0.28), L - 0.28)
        m.box(P, w, u - 0.28, u + 0.28, -0.3, 0.14, 7.0, 11.3, "FLR")
        m.box(P, GR, u - 0.3, u + 0.3, 0, 0.17, 7.0, 8.5 - 0.1 * k, "FLRT")
        m.box(P, w, u - 0.2, u + 0.2, 0, 0.24, 10.8, 11.3, "FLRD")
        m.box(P, trim, u - 0.12, u + 0.12, 0.24, 0.27, 10.92, 11.2, "FLRTD")
    units = (("w",), ("w", "d", "w"), ("w",), ("w", "d", "w"))
    for k in range(4):
        a, b = k * B + (0.56 if k == 0 else 0.28), (k + 1) * B - (0.56 if k == 3 else 0.28)
        z = 8.05 - 0.09 * k
        if m.far:
            m.glass(a, b, z + 0.45, 11.3, -0.05, True, "rb_shop")
            m.fq(P, GR, a, b, 7.0, z + 0.45, -0.02)
            continue
        m.fq(P, "#1c1d1e", a, b, 7.0, 11.3, -0.62)
        un = units[k]
        sh = {1: [1.0], 3: [0.36, 0.28, 0.36]}[len(un)]
        q0 = a
        for kind, f in zip(un, sh):
            q1 = q0 + (b - a) * f
            if kind == "d":
                r = -0.6
                for u, s in ((q0, 1), (q1, -1)):
                    q = [(u, 0, 7.0), (u, r, 7.0), (u, r, 11.3), (u, 0, 11.3)]
                    m.face(q if s > 0 else q[::-1], P, w)
                m.box(P, "#8d8a82", q0, q1, r, 0.02, 7.0, z + 0.03, "FT")
                for j in range(2):
                    e0, e1 = q0 + 0.06 + (q1 - q0 - 0.12) * j / 2, q0 + 0.06 + (q1 - q0 - 0.12) * (j + 1) / 2
                    m.fq(P, w, e0, e1, z, z + 2.2, r + 0.02)
                    m.glass(e0 + 0.1, e1 - 0.1, z + 0.35, z + 2.08, r + 0.035, True, "rb_shop")
                m.glass(q0 + 0.05, q1 - 0.05, z + 2.28, 11.25, r + 0.02, True, "rb_shop")
            else:
                m.box(P, GR, q0, q1, -0.29, 0.05, 7.0, z + 0.45, "FLRT")
                m.glass(q0, q1, z + 0.45, 11.3, -0.05, True, "rb_shop")
                n = max(1, int(round((q1 - q0) / 1.75)))
                for j in range(n + 1):
                    u = q0 + (q1 - q0) * j / n
                    m.box(P, w, u - 0.045, u + 0.045, -0.05, 0.03, z + 0.45, 11.3, "FLR")
                m.box(P, w, q0, q1, -0.05, 0.04, 10.42, 10.5, "FTD")
                n = int((q1 - q0) / 0.3)
                for j in range(1, n):                      # bronze-green leaded top lights
                    u = q0 + (q1 - q0) * j / n
                    m.fq(P, IR, u - 0.012, u + 0.012, 10.5, 11.3, -0.04)
                for zz in (10.77, 11.03):
                    m.fq(P, IR, q0, q1, zz - 0.012, zz + 0.012, -0.04)
            q0 = q1


MODELS = [("sx_castle", [barber_curios, pink_shop, grey_office, hairdresser, timber_house2, weatherboard2]), ("sx_guild", [bookshop2, columns2, range_1928])]

try:
    lines, parts, far = [], [], []
    for name, fns in MODELS:
        m = Mesh()
        for f in fns:
            t0 = m.tris()
            f(m)
            parts.append("   %s: %d tris" % (f.__name__, m.tris() - t0))
        lines += rb_common.export(name, [(name, m)], ORIGIN)
    for name, fns in MODELS:
        m = Mesh(far=True)
        for f in fns:
            t0 = m.tris()
            f(m)
            parts.append("   %s far: %d tris" % (f.__name__, m.tris() - t0))
        far.append((name + "_far", m))
    lines += rb_common.export("sx_upfar", far, ORIGIN)
    with open(LOG, "w") as f:
        f.write("\n".join(lines + parts) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nFAILED\n")
