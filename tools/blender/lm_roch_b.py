# The middle of Rochester High Street, from the Esplanade end to George Lane: 17 mapped buildings redrawn on their
# own OpenStreetMap outlines (docs/ROCHESTER_REFS.md notes 04 to 07). Shapes were judged by eye against the owner's
# reference pictures and sized from the map outlines, the tile heights and LIDAR; shop boards carry trade words only.
#
#   rb_gables  castle side, west: B7 B6 B5 (buff brick shops), B40 B39 B38 (three gabled houses)
#   rb_bull    castle side: B36, the Royal Victoria and Bull Hotel
#   rb_castle  castle side, east: B35 B34 B33 B32 B31 B30 (shops), B29 (timber house), B28 (weatherboard house)
#   rb_stone   guildhall side: B11, the stone front
#   rb_guild   guildhall side: B42 (yellow bookshop), B12 (columned front), B13 (pediment front)
#   rb_far     all of them again, plain, for the distance
#
# Heights are the game's own (absolute metres), so every model is placed at y = 0.
# Run: blender-launcher.exe --background --python tools/blender/lm_roch_b.py      (log: tools/blender/roch_b.log)
import math, os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rb_common
from rb_common import Mesh, HERE

LOG = os.path.join(HERE, "roch_b.log")
ORIGIN = (-1895.0, -90.0)

P, BR, SK, PL, ST, TI, SL, BD = "rb_paint", "rb_brick", "rb_stock", "rb_plaster", "rb_stone", "rb_tile", "rb_slate", "rb_board"
WHITE, CREAM, BLACK, OAK = "#ece9e0", "#ede3cb", "#17171a", "#231e1b"
GOLD, LEAD = "#cfa64a", "#4d5157"
ROOF = (P, "#4a4b4f")

FOOT = {
    "B5": [(-1936.4, -115.8), (-1932.6, -111.8), (-1921.0, -122.4), (-1924.4, -126.3)],
    "B6": [(-1924.4, -126.3), (-1928.6, -131.0), (-1940.8, -120.5), (-1936.4, -115.8)],
    "B7": [(-1933.1, -136.1), (-1943.13, -126.24), (-1944.22, -124.19), (-1940.8, -120.5), (-1928.6, -131.0)],     # its far corner cut off: it stood in the road
    "B11": [(-1900.9, -117.8), (-1896.3, -110.1), (-1880.6, -118.8), (-1885.2, -127.2), (-1888.5, -125.4)],
    "B12": [(-1879.1, -76.8), (-1874.2, -69.4), (-1872.3, -70.3), (-1854.2, -80.0), (-1856.1, -83.6), (-1862.0, -80.0), (-1864.4, -84.0)],
    "B13": [(-1872.3, -70.3), (-1863.3, -55.7), (-1859.6, -49.6), (-1840.7, -61.3), (-1841.9, -64.3), (-1839.4, -65.75),    # the mapped corner at (-1843, -75) stood across the end of Parrs Head Mews
            (-1849.5, -71.9), (-1854.2, -80.0)],
    "B28": [(-1885.3, -52.4), (-1884.6, -51.1), (-1887.6, -49.0), (-1885.4, -45.6), (-1884.5, -46.2), (-1874.3, -52.9), (-1876.9, -58.3)],
    "B29": [(-1888.1, -50.5), (-1889.3, -52.0), (-1887.3, -53.4), (-1890.8, -58.6), (-1881.0, -65.5), (-1876.9, -58.3), (-1885.3, -52.4)],
    "B30": [(-1883.3, -69.3), (-1881.0, -65.5), (-1890.8, -58.6), (-1891.5, -59.8), (-1893.1, -62.5), (-1890.4, -64.3)],
    "B31": [(-1885.6, -73.7), (-1883.7, -70.3), (-1883.3, -69.3), (-1890.4, -64.3), (-1893.1, -62.5), (-1902.0, -55.0), (-1904.7, -58.5), (-1895.7, -66.2)],
    "B32": [(-1898.4, -69.3), (-1888.1, -77.7), (-1885.6, -73.7), (-1895.7, -66.2), (-1904.7, -58.5), (-1907.2, -61.5)],
    "B33": [(-1890.5, -81.8), (-1888.1, -77.7), (-1898.4, -69.3), (-1901.3, -72.3)],
    "B34": [(-1894.4, -87.6), (-1890.5, -81.8), (-1901.3, -72.3), (-1902.6, -74.0), (-1905.2, -78.4)],
    "B35": [(-1898.1, -93.0), (-1894.4, -87.6), (-1905.2, -78.4), (-1906.2, -77.3), (-1907.1, -78.1), (-1918.9, -66.3), (-1922.3, -69.8)],
    # the hotel is two blocks, one each side of the mapped yard road; the front range bridges it (bull())
    "B36L": [(-1898.1, -93.0), (-1922.3, -69.8), (-1927.5, -75.9), (-1916.2, -87.8), (-1916.47, -88.06), (-1909.98, -92.90), (-1901.96, -98.90)],
    "B36R": [(-1911.3, -113.2), (-1904.97, -103.51), (-1912.99, -97.51), (-1920.44, -91.94), (-1920.8, -92.3), (-1926.8, -89.2), (-1933.8, -82.2),
             (-1938.4, -87.3), (-1920.8, -101.4), (-1922.9, -104.4)],
    "B38": [(-1913.6, -116.8), (-1911.3, -113.2), (-1922.9, -104.4), (-1926.5, -101.8), (-1928.6, -104.1), (-1925.7, -106.9)],
    "B39": [(-1915.8, -120.4), (-1913.6, -116.8), (-1925.7, -106.9), (-1926.0, -107.4), (-1930.4, -104.4), (-1932.1, -106.8), (-1928.9, -109.5), (-1925.6, -112.3)],
    "B40": [(-1921.0, -122.4), (-1918.4, -124.3), (-1915.8, -120.4), (-1925.6, -112.3), (-1927.6, -114.6), (-1930.9, -111.9), (-1928.9, -109.5),
            (-1932.1, -106.8), (-1934.7, -110.2), (-1932.6, -111.8)],
    "B42": [(-1868.0, -88.8), (-1838.7, -102.3), (-1831.7, -99.7), (-1864.4, -84.0), (-1879.1, -76.8), (-1882.1, -81.9)],
}


def on(m, left, right):
    m.frame(left, right)
    return m.L


def body(m, foot, surf, col, z0, z1, inset=0.3, top=ROOF, clip=None, low=None):
    """The mapped outline as a plain block behind the front, whose own line is moved back by `inset`. clip: keep only the first `clip` metres back from the street. low: (z, inset) a
    deeper setback below z, so the shop lobbies stay open; the party walls are carried forward beside them."""
    if low:
        body(m, foot, surf, col, z0, low[0], low[1], top, clip)
        m.box(surf, col, 0.01, m.L - 0.01, -low[1], -0.35, z0, low[0], "LR")
        z0 = low[0]
    if clip is None:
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


def plain_sash(m, u, z, w, h, o=0.0, sill="#cfc4aa"):
    """A flat sash on a plain wall, for sides seen from a little way off."""
    m.fq(P, WHITE, u - w / 2 - 0.08, u + w / 2 + 0.08, z - 0.08, z + h + 0.08, o + 0.03)
    m.glass(u - w / 2, u + w / 2, z, z + h / 2 - 0.03, o + 0.045)
    m.glass(u - w / 2, u + w / 2, z + h / 2 + 0.03, z + h, o + 0.045, False)
    if not m.far:
        m.box(P, sill, u - w / 2 - 0.15, u + w / 2 + 0.15, o, o + 0.1, z - 0.2, z - 0.08, "FLRTD")


def blocked(m, surf, col, head, u, z, w, h, o=0.0, sill="#cfc4aa"):
    """A window long since bricked up: other bricks between a flat arch and a stone sill."""
    m.fq(surf, col, u - w / 2, u + w / 2, z, z + h, o + 0.012)
    m.fq(surf, head, u - w / 2 - 0.12, u + w / 2 + 0.12, z + h, z + h + 0.26, o + 0.018)
    if not m.far:
        m.box(P, sill, u - w / 2 - 0.12, u + w / 2 + 0.12, o, o + 0.08, z - 0.13, z, "FLRTD")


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


# ------------------------------------------------------------------------------------ B5 B6 B7: buff brick shops
BUFF = "#ab9468"


def buff_front(m, L, z0, eave, n, fa, fb, shop_col, layout, text, tcol, seed=0, fcol=None, end=0.0):
    wins = row(n, 0, L, 11.4, 1.0, 1.75, arch=0.3, frame="#e9e5da", nx=1, nz=2)
    m.wall(SK, BUFF, 0, L, 10.4, eave, wins)
    if not m.far:
        for x in wins:                                  # soldier course over each curved head
            n2 = 6
            hw, d = x["w"] / 2, x["z"] + x["h"]
            for k in range(n2):
                a0, a1 = math.pi * k / n2, math.pi * (k + 1) / n2
                p, q = (x["u"] - hw * math.cos(a0), d - 0.3 + 0.3 * math.sin(a0)), (x["u"] - hw * math.cos(a1), d - 0.3 + 0.3 * math.sin(a1))
                m.line("#8d7850", (p[0], p[1] + 0.11), (q[0], q[1] + 0.11), 0.22, 0.008, "rb_stock")
    m.box(SK, "#a08a5e", 0, L, 0, 0.08, 11.05, 11.17, "FTD")
    # corbelled eaves
    m.box(SK, BUFF, 0, L, 0, 0.1, eave - 0.62, eave - 0.4, "FD")
    m.dentils("#9a8458", 0, L, 0.32, 0.16, 0.18, 0, 0.14, eave - 0.4, SK)
    m.box(SK, BUFF, 0, L, -0.3, 0.2, eave - 0.22, eave, "FTDLR")
    m.shop(0, L - end, z0, 10.95, shop_col, layout, fascia=0.62, text=text, tcol=tcol, fcol=fcol, o=0.0, cornice=0.14)


def b567(m):
    L = on(m, (-1921.0, -122.4), (-1924.4, -126.3))
    body(m, "B5", SK, BUFF, 6.6, 14.7, low=(10.4, 1.0))
    buff_front(m, L, 7.8, 14.95, 2, 0, 0, "#4b1822", [["d", 1.0], ["a", 3.4]], "CURRY HOUSE", "#efe6d4")
    m.roof_u(TI, "#72472c", 0, L, -9.0, -0.1, 14.9, 2.6, (SK, BUFF))
    L = on(m, (-1924.4, -126.3), (-1928.6, -131.0))
    body(m, "B6", SK, BUFF, 6.0, 15.2, low=(10.3, 1.0))
    buff_front(m, L, 7.52, 15.3, 2, 0, 0, "#d8b9ba", [["p", 1.05], ["a", 4.2]], "NAIL BAR", "#a5803c")
    m.roof_u(TI, "#72472c", 0, L, -9.0, -0.1, 15.25, 2.5, (SK, BUFF))
    m.chimney(0.2, -4.5, 16.0, 19.0, 1.3, 0.7, "#8a6a4c", 4)
    L = on(m, (-1928.6, -131.0), (-1933.1, -136.1))
    body(m, "B7", SK, "#a08a62", 6.2, 15.2, low=(10.3, 1.0))
    buff_front(m, L, 7.48, 15.3, 3, 0, 0, "#22362f", [["w", 2.2], ["d", 1.0], ["w", 2.6]], "TRATTORIA", "#e2cf9a", end=0.3)      # its cornice stops short of the road
    m.roof_u(TI, "#72472c", 0, L, -9.0, -0.1, 15.25, 2.5, (SK, BUFF))
    m.chimney(L - 0.5, -4.5, 16.0, 18.8, 1.2, 0.7, "#8a6a4c", 3)
    # its long side to the Esplanade: a string course, sashes, and some of them bricked up
    L = on(m, FOOT["B7"][0], FOOT["B7"][1])
    m.box(SK, "#8f7a54", 0.4, L - 0.1, 0, 0.04, 10.75, 10.95, "FTD")
    m.box(SK, "#8f7a54", 0.4, L - 0.1, 0, 0.06, 14.95, 15.2, "FTD")
    for k, u in enumerate((3.0, 6.1, 9.2, 12.2)):
        for z, h in ((8.35, 1.7), (11.9, 1.75)):
            if (k, z) in ((0, 8.35), (2, 8.35), (1, 11.9)):
                blocked(m, SK, "#8d7750", "#7f6540", u, z, 1.0, h)
            else:
                plain_sash(m, u, z, 1.0, h)
    # the short return between the brick shops and the white house: white below, buff brick above
    L = on(m, (-1918.4, -124.3), (-1921.0, -122.4))
    m.wall(PL, "#efede6", 0, L, 7.0, 10.75, [], o=0.02)
    m.wall(SK, BUFF, 0.75, L, 10.75, 15.0, [], o=0.1)
    m.box(PL, "#efede6", 0.6, L, 0, 0.22, 10.6, 10.85, "FLRTD")
    m.box(SK, BUFF, 0.7, L, 0, 0.24, 14.75, 15.0, "FLRTD")
    m.box(P, BLACK, 0, L, 0, 0.06, 7.0, 8.15, "FT")
    m.box(P, "#571a26", 1.75, 2.35, 0.1, 0.16, 11.3, 13.5, "FLRTD")
    m.box(P, "#571a26", 1.45, 2.35, 0.02, 0.1, 8.9, 10.2, "FLRTD")
    for k, c in enumerate("CURRY"):
        m.text(c, 2.05, 13.15 - k * 0.38, 0.24, 0.165, "#efe6d4")


# ------------------------------------------------------------------------------------ B40 B39 B38: three gabled houses
def gable_front(m, col, L, z0, eave, apex, o, wins=()):
    """The triangular head of a gabled front, with bargeboards."""
    m.plate(PL, col, [(0, eave), (L, eave), (L / 2, apex)], o - 0.2, o, False)


def barge(m, L, eave, apex, o, col=OAK, t=0.26):
    k = (apex - eave) / (L / 2)
    x = 0.25
    m.bar(P, col, (-x, eave - x * k + 0.05), (L / 2, apex + 0.05), t, o - 0.25, o + 0.12)
    m.bar(P, col, (L / 2, apex + 0.05), (L + x, eave - x * k + 0.05), t, o - 0.25, o + 0.12)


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


def gables(m):
    white = "#efede6"
    # --- B40: plain white rendered gable over a black shopfront
    L = on(m, (-1915.8, -120.4), (-1918.4, -124.3))
    body(m, "B40", PL, "#e6e2d8", 6.8, 12.6, inset=0.6, low=(10.3, 1.3))
    o, J, E, A = 0.12, 10.5, 13.0, 15.75
    m.wall(PL, white, 0, L, J, E, [dict(u=2.35, z=11.15, w=1.6, h=1.05, kind="lead", nx=2, frame=OAK, sill=OAK, rev=0.05)], o=o, thick=0.9)
    if m.far:
        gable_front(m, white, L, J, E, A, o)
    else:
        # head of the gable round the upper window
        a, b, c, d = 1.55, 3.15, 13.1, 14.15
        k = (A - E) / (L / 2)
        m.face([(0, o, E), (L, o, E), (L - (c - E) / k, o, c), ((c - E) / k, o, c)], PL, white)
        m.face([((c - E) / k, o, c), (a, o, c), (a, o, d), ((d - E) / k, o, d)], PL, white)
        m.face([(b, o, c), (L - (c - E) / k, o, c), (L - (d - E) / k, o, d), (b, o, d)], PL, white)
        m.face([((d - E) / k, o, d), (L - (d - E) / k, o, d), (L / 2, o, A)], PL, white)
        m.sash(dict(kind="lead", nx=2, frame=OAK), a, b, c, d, o - 0.04)
        m.box(P, OAK, a - 0.12, b + 0.12, o, o + 0.12, d, d + 0.12, "FLRTD")
        m.box(P, OAK, 1.35, 3.35, o, o + 0.16, 12.2, 12.33, "FLRTD")
    barge(m, L, E, A, o)
    m.roof_o(TI, "#6d3f29", 0, L, -8.5, o + 0.1, E, A - E, back=(PL, white))
    jetty(m, L, J, -0.6, o)
    m.shop(0, L, 7.88, J - 0.14, "#1b1a1c", [["w", 2.2], ["d", 1.0], ["w", 1.2]], fascia=0.42, o=-0.45, text="TEA ROOM", tcol="#e6dcc2", th=0.2, cornice=0.08, stall=0.45, transom=0.0)
    m.box(P, OAK, L - 0.22, L, -0.45, o - 0.1, 7.0, J, "FLR")
    # --- B39: tall close-timbered gable
    L = on(m, (-1913.6, -116.8), (-1915.8, -120.4))
    body(m, "B39", PL, "#d9d4c8", 6.9, 12.8, inset=0.6, low=(10.5, 1.3))
    o, J, E, A = 0.18, 10.72, 13.05, 16.4
    W2 = dict(kind="lead", frame=OAK, sill=None, rev=0.03)
    m.wall(PL, white, 0, L, J, E, [dict(u=2.1, z=11.55, w=1.75, h=0.62, nx=2, **W2), dict(u=2.1, z=12.27, w=1.75, h=0.62, nx=2, **W2),
                                   dict(u=0.65, z=12.27, w=0.85, h=0.62, nx=1, **W2), dict(u=3.55, z=12.27, w=0.85, h=0.62, nx=1, **W2)], o=o, thick=0.9)
    studs(m, [0.1, 1.15, 3.05, L - 0.1], J, E, o, 0.2)
    studs(m, [0.6, 1.65, 2.1, 2.55, 3.55], J, 11.45, o)
    for z in (J + 0.1, 11.47, 12.2, E - 0.08):
        rail(m, 0, L, z, o, 0.17)
    gable_front(m, white, L, J, E, A, o)
    k = (A - E) / (L / 2)
    studs(m, [L / 2], E, A - 0.3, o, 0.18)
    rail(m, (14.75 - E) / k, L - (14.75 - E) / k, 14.75, o, 0.17)
    for sg in (-1, 1):                                    # curved braces, in three straight lengths
        q = [(L / 2 + sg * 0.12, 14.7), (L / 2 + sg * 0.62, 14.35), (L / 2 + sg * 1.0, 13.8), (L / 2 + sg * 1.25, E)]
        for p0, p1 in zip(q, q[1:]):
            m.bar(P, OAK, p0, p1, 0.15, o - 0.02, o + 0.05)
        m.bar(P, OAK, (L / 2 + sg * 0.65, E), (L / 2 + sg * 0.45, 14.7), 0.1, o - 0.02, o + 0.04)
        m.bar(P, OAK, (L / 2, A - 0.75), (L / 2 + sg * 0.6, 14.75), 0.12, o - 0.02, o + 0.045)
    barge(m, L, E, A, o)
    m.roof_o(TI, "#6d3f29", 0, L, -9.0, o + 0.1, E, A - E, back=(PL, white))
    jetty(m, L, J, -0.6, o)
    m.shop(0, L, 8.0, J - 0.14, "#4a2f1d", [["w", 1.6], ["d", 1.0], ["w", 1.5]], fascia=0.45, o=-0.45, text="PANTRY", tcol="#d9b04c", th=0.24, cornice=0.1, stall=0.75, transom=0.55)
    m.chimney(L + 0.1, -5.5, 14.0, 18.0, 1.3, 0.8, "#7a4636", 3)
    # --- B38: lower timbered gable
    L = on(m, (-1911.3, -113.2), (-1913.6, -116.8))
    body(m, "B38", PL, "#d9d4c8", 6.9, 12.8, inset=0.6, low=(10.5, 1.3))
    o, J, E, A = 0.1, 10.8, 13.05, 15.75
    m.wall(PL, white, 0, L, J, E, [dict(u=L / 2, z=12.2, w=L - 0.4, h=0.7, nx=4, **W2)], o=o, thick=0.9)
    studs(m, [0.1 + (L - 0.2) * k / 8 for k in range(9)], J, 12.12, o, 0.15)
    for z in (J + 0.1, 12.12, E - 0.08):
        rail(m, 0, L, z, o, 0.17)
    studs(m, [0.1, L - 0.1], J, E, o, 0.2)
    gable_front(m, white, L, J, E, A, o)
    k = (A - E) / (L / 2)
    studs(m, [L / 2], E, A - 0.3, o, 0.17)
    rail(m, (14.45 - E) / k, L - (14.45 - E) / k, 14.45, o, 0.16)
    for sg in (-1, 1):
        q = [(L / 2 + sg * 0.1, 14.4), (L / 2 + sg * 0.7, 14.0), (L / 2 + sg * 1.3, E)]
        for p0, p1 in zip(q, q[1:]):
            m.bar(P, OAK, p0, p1, 0.14, o - 0.02, o + 0.05)
        m.bar(P, OAK, (L / 2 + sg * 0.55, E), (L / 2 + sg * 0.45, 14.15), 0.1, o - 0.02, o + 0.04)
    barge(m, L, E, A, o)
    m.roof_o(TI, "#6d3f29", 0, L, -9.0, o + 0.1, E, A - E, back=(PL, white))
    jetty(m, L, J, -0.6, o)
    m.shop(0, L, 8.06, J - 0.14, "#201d1c", [["w", 2.6], ["d", 1.0]], fascia=0.45, o=-0.45, text="COFFEE", tcol="#d8cfae", th=0.22, cornice=0.1, stall=0.5, transom=0.55)
    m.box(P, OAK, 0, 0.2, -0.45, o - 0.05, 7.4, J, "FLR")
    m.hang(L * 0.45, 11.75, 0.5, 0.95, BLACK, None, arm=0.75)


# ------------------------------------------------------------------------------------ B36: Royal Victoria and Bull Hotel
def bull(m):
    L = on(m, (-1898.1, -93.0), (-1911.3, -113.2))       # 24.13 m, left end next to B35
    brick, cream = "#64553f", "#f1e2cf"
    S = 18.58                                             # the taller entrance part runs from here to the right end
    G, T, E, TE = 8.25, 12.2, 18.3, 19.55
    # The carriage passage is the mapped yard road, open right through: 5.5 m wide and 3.8 m high under the front range,
    # and open to the sky behind it. Its sides follow the road, which runs a little askew.
    pa, pb, PZ, DP = 7.05, 12.55, 12.5, 10.0
    qa, qb = pa - 0.063 * DP, pb - 0.063 * DP             # the sides at the back of the front range
    body(m, "B36L", BR, brick, 7.0, 16.9)
    body(m, "B36R", BR, brick, 7.0, 16.9)
    lin = "#d9cdb2"
    m.face([(pa + 0.02, 0, 7.4), (qa + 0.02, -DP, 7.4), (qa + 0.02, -DP, PZ), (pa + 0.02, 0, PZ)], PL, lin)
    m.face([(qb - 0.02, -DP, 7.4), (pb - 0.02, 0, 7.4), (pb - 0.02, 0, PZ), (qb - 0.02, -DP, PZ)], PL, lin)
    m.face([(qa, -DP, PZ), (qb, -DP, PZ), (pb, 0, PZ), (pa, 0, PZ)], PL, "#cfc4aa")
    m.face([(qb, -DP, PZ), (qa, -DP, PZ), (qa, -DP, 16.9), (qb, -DP, 16.9)], BR, brick)
    if not m.far:
        # black dado like the front's, stone kerbs, and the yard gates folded back against the walls
        def strip(col, z0, z1, d0, d1, off):
            for u0, sg in ((pa, 1), (pb, -1)):
                p = [(u0 - 0.063 * d + sg * off, -d) for d in (d0, d1)]
                q = [(p[0][0], p[0][1], z0), (p[1][0], p[1][1], z0), (p[1][0], p[1][1], z1), (p[0][0], p[0][1], z1)]
                m.face(q if sg > 0 else [q[1], q[0], q[3], q[2]], P, col)
        strip(BLACK, 7.4, G + 1.15, 0.0, DP, 0.03)
        strip("#23262a", 8.75, 11.7, 7.0, 9.6, 0.07)
        for z in (9.1, 10.2, 11.3):
            strip("#33373c", z, z + 0.12, 7.0, 9.6, 0.075)
        f = (m.a, m.r, m.i, m.L)
        on(m, (-1912.99, -97.51), (-1909.98, -92.90))      # over the arch, seen from the yard
        for u in (1.45, 3.85):
            plain_sash(m, u, 13.6, 1.0, 1.8)
        m.a, m.r, m.i, m.L = f

    # --- the main range: cream ground floor, dark brick above, eight bays
    n = 8
    us = [S * (k + 0.5) / n for k in range(n)]
    gw = [dict(u=u, z=9.35, w=0.95, h=2.0, frame="#f3ecd8", sill=BLACK, nx=1, nz=2) for u in us if u < pa - 0.6 or u > pb + 0.6]
    m.wall(PL, cream, 0, pa, G - 1.2, T, [x for x in gw if x["u"] < pa])
    m.wall(PL, cream, pb, S, G - 1.2, T, [x for x in gw if x["u"] > pb])
    m.box(P, BLACK, 0, pa, 0, 0.05, G - 1.2, G + 0.55, "FT")
    m.box(P, BLACK, pb, S, 0, 0.05, G - 1.2, G + 0.55, "FT")
    m.box(P, "#26262a", 0, pa, 0, 0.12, T, T + 0.14, "FTD")
    m.box(P, "#26262a", pb, S, 0, 0.12, T, T + 0.14, "FTD")
    m.fq(BR, brick, 0, pa, T, PZ, 0)
    m.fq(BR, brick, pb, S, T, PZ, 0)
    red = (BR, "#7a4f39")
    # the windows over the porch have higher sills
    m.wall(BR, brick, 0, S, PZ, E, [dict(u=u, z=12.72 if u < pa - 0.8 or u > pb + 0.8 else 13.0, w=1.12, h=2.2 if u < pa - 0.8 or u > pb + 0.8 else 1.92,
                                         frame=WHITE, nx=2, nz=2) for u in us] +
           [dict(u=u, z=16.3, w=1.08, h=1.5, frame=WHITE, nx=2, nz=2) for u in us], lintel=red)
    # eaves cornice with modillions, hipped slate roof on the front range
    m.box(P, "#d5c7a6", 0, S, 0, 0.18, E - 0.3, E, "FD")
    m.dentils("#c9ba98", 0, S, 0.5, 0.2, 0.18, 0, 0.42, E, P)
    m.box(P, "#ddd0b0", -0.05, S + 0.02, -0.4, 0.5, E + 0.18, E + 0.42, "FTDL")
    m.box(P, "#2d2f33", -0.05, S + 0.02, 0.4, 0.62, E + 0.42, E + 0.54, "FTD")
    m.box(BR, brick, 0, S, -10.0, -0.3, 16.5, E + 0.3, "LK")
    m.roof_u(SL, "#54504d", -0.05, S, -10.0, 0.4, E + 0.4, 2.3, (BR, brick), over=0.1)
    # the hotel's name in raised red letters between the two rows of windows
    m.text("ROYAL VICTORIA & BULL HOTEL", S * 0.5, 15.62, 0.62, 0.1, "#b32a2c", S * 0.9, extrude=0.06)

    pitch(m, [(-1907.8, -83.7), (-1922.3, -69.8), (-1927.5, -75.9), (-1914.3, -89.4)], 16.9, 2.4)
    pitch(m, [(-1920.8, -92.3), (-1933.8, -82.2), (-1938.4, -87.3), (-1925.4, -97.7)], 16.9, 2.2)
    # --- porch: flat canopy with an iron cresting, two cream posts, the royal arms standing on it
    c = (pa + pb) / 2
    for u in (pa - 0.32, pb + 0.32):
        m.box(PL, cream, u - 0.24, u + 0.24, 0, 0.5, 7.4, PZ, "FLR")
        m.box(P, BLACK, u - 0.3, u + 0.3, 0, 0.58, 7.4, 8.75, "FLRT")
    m.box(P, "#e6dcc2", pa - 0.75, pb + 0.75, 0, 1.25, PZ, PZ + 0.28, "FLRTD")
    m.box(P, "#1e1f22", pa - 0.8, pb + 0.8, 0, 1.3, PZ + 0.28, PZ + 0.36, "FLRT")
    if not m.far:
        w = pb - pa + 1.5
        for k in range(26):
            u = pa - 0.75 + w * (k + 0.5) / 26
            m.fq(P, "#1e1f22", u - 0.035, u + 0.035, PZ + 0.02, PZ + 0.28, 1.262)
        # arms: shield with four quarters, crown, and a gold lion and a white unicorn either side
        z = PZ + 0.36
        m.box(P, "#cbb88e", c - 1.05, c + 1.05, 0.55, 1.05, z, z + 0.16, "FLRTD")
        z += 0.16
        sh = [(c - 0.32, z + 0.35), (c, z + 0.02), (c + 0.32, z + 0.35), (c + 0.32, z + 0.85), (c - 0.32, z + 0.85)]
        m.plate(P, "#a82a2c", sh, 0.65, 0.92)
        m.face([(c, 0.93, z + 0.45), (c + 0.32, 0.93, z + 0.45), (c + 0.32, 0.93, z + 0.85), (c, 0.93, z + 0.85)], P, "#c9a240")
        m.face([(c, 0.93, z + 0.02), (c, 0.93, z + 0.45), (c - 0.32, 0.93, z + 0.45), (c - 0.32, 0.93, z + 0.35)], P, "#28457c")
        m.plate(P, GOLD, [(c - 0.22, z + 0.87), (c + 0.22, z + 0.87), (c + 0.27, z + 1.12), (c + 0.12, z + 1.0), (c, z + 1.2), (c - 0.12, z + 1.0), (c - 0.27, z + 1.12)], 0.7, 0.9)
        for sg, col in ((-1, "#b98a3a"), (1, "#d9d2c0")):
            pts = [(0.4, 0.0), (0.62, 0.0), (0.66, 0.32), (0.86, 0.0), (1.02, 0.05), (0.86, 0.45), (0.78, 0.78), (0.7, 0.98), (0.6, 1.1), (0.42, 1.04), (0.4, 0.9), (0.5, 0.82), (0.36, 0.62), (0.5, 0.5)]
            pp = [(c + sg * a, z + b) for a, b in pts]
            m.plate(P, col, pp if sg > 0 else pp[::-1], 0.68, 0.88)
    # hanging sign: a crown on white
    if not m.far:
        u = pb + 1.35
        m.hang(u, 13.75, 1.0, 1.25, "#f2f0ea", None, arm=1.55, edge="#26262a")
        for sg in (-1, 1):
            q = [(-0.3, 0.05), (0.3, 0.05), (0.36, 0.42), (0.18, 0.26), (0, 0.5), (-0.18, 0.26), (-0.36, 0.42)]
            q = [(u + sg * 0.036, 0.97 + a, 13.75 + b - 0.05) for a, b in q]
            m.face(q if sg < 0 else q[::-1], P, "#c6963a")
            m.text("THE BULL", u + sg * 0.036, 13.35, 0.14, 0.97, "#2b2b2e", 0.8, side="L" if sg < 0 else "R")

    # --- the taller entrance part: big moulded arch under two rows of sashes
    W = L - S
    c = S + W / 2
    m.wall(BR, brick, S, L, 12.4, TE, row(3, S + 0.25, L - 0.2, 13.25, 0.95, 2.1, frame=WHITE, nx=2, nz=2) +
           row(3, S + 0.25, L - 0.2, 16.75, 0.95, 1.5, frame=WHITE, nx=2, nz=2), o=0.05, lintel=red)
    m.box(BR, "#4e3d33", S - 0.03, L + 0.03, -0.35, 0.16, TE, TE + 0.2, "FLRTD")
    m.box(P, "#8d8778", S - 0.03, L + 0.03, -0.35, 0.2, TE + 0.2, TE + 0.3, "FLRTD")
    m.box(BR, brick, S, L - 0.02, -9.5, -0.3, 16.5, TE, "LK")
    m.box(PL, "#bfa271", S, L - 0.01, -9.5, -1.3, 13.0, TE, "R")             # rendered flank over the timbered houses
    m.box(BR, brick, S, L, -1.3, -0.3, 12.4, TE, "R")
    m.roof_u(SL, "#54504d", S - 0.1, L + 0.1, -9.5, -0.2, TE, 1.9, None, over=0.05, hip=2.0)
    m.chimney(L - 0.6, -4.2, 17.0, 22.4, 1.0, 1.7, "#7a4636", 0)
    m.chimney(S - 6.0, -5.0, 19.5, 22.3, 1.5, 0.8, "#6d4433", 4)
    m.chimney(0.6, -5.0, 19.0, 21.9, 1.0, 0.8, "#6d4433", 3)
    # the arch: cream face with an elliptical opening, a dark tympanum and a glazed door screen under it
    o, sp, ax, ay, top = 0.28, 10.35, 2.05, 1.85, 12.45
    N = 4 if m.far else 14
    arc = [(c + ax * math.cos(math.pi * k / N), sp + ay * math.sin(math.pi * k / N)) for k in range(N + 1)]
    for sg in (-1, 1):
        e = S if sg < 0 else L
        a = c + sg * ax
        m.fq(PL, cream, min(e, a), max(e, a), G - 0.9, sp, o)
        half = [q for q in arc if (q[0] - c) * sg >= -1e-6]
        half = sorted(half, key=lambda q: q[1])
        pts = half + [(c, top), (e, top), (e, sp)]
        m.face([(q[0], o, q[1]) for q in (pts if sg < 0 else pts[::-1])], PL, cream)
        m.box(P, "#24302e", min(e, a) - 0.02, max(e, a) + 0.02, 0, o + 0.05, 7.2, 9.45, "FLRT")   # polished dark base
        m.box(PL, cream, min(e, a), max(e, a), -0.3, o, G - 0.9, top, "LR")
    m.box(PL, "#f2ead6", S - 0.12, L + 0.06, 0, o + 0.12, top - 0.02, top + 0.12, "FLRTD")
    m.dentils("#e4d9bf", S, L, 0.2, 0.1, 0.1, 0, o + 0.18, top + 0.12)
    m.box(PL, "#f2ead6", S - 0.18, L + 0.1, 0, o + 0.34, top + 0.22, top + 0.42, "FLRTD")
    m.face([(q[0], 0.02, q[1]) for q in arc], P, "#2b1f1a")
    if not m.far:
        for q, r in zip(arc, arc[1:]):                                       # soffit and moulding of the arch
            m.face([(r[0], o, r[1]), (q[0], o, q[1]), (q[0], 0.0, q[1]), (r[0], 0.0, r[1])][::-1], PL, cream)
        for f, col in ((1.045, "#fbf5e6"), (1.12, "#cfc3a6")):
            big = [(c + (q[0] - c) * f, sp + (q[1] - sp) * f) for q in arc]
            for q, r in zip(big, big[1:]):
                m.line(col, r, q, 0.05, o + 0.012)
        for f in (0.62,):                                                   # gold ring round the lettering
            ring = [(c + 1.0 * math.cos(2 * math.pi * k / 20), 11.2 + 0.72 * math.sin(2 * math.pi * k / 20)) for k in range(21)]
            for q, r in zip(ring, ring[1:]):
                m.line(GOLD, q, r, 0.025, 0.03)
        m.text("COCKTAILS", c, 11.15, 0.24, 0.05, GOLD, 1.7)
        # raised BULL and HOTEL following the curve either side of the bull's head
        for word, a0, a1 in (("BULL", 152, 118), ("HOTEL", 64, 26)):
            for k, ch in enumerate(word):
                t = math.radians(a0 + (a1 - a0) * (k + 0.5) / len(word))
                m.text(ch, c + 2.33 * math.cos(t), sp + 2.08 * math.sin(t) * 0.94, 0.27, o + 0.02, "#cdbf9d", turn=t - math.pi / 2)
        for sg in (-1, 1):                                                  # swags
            q = [(c + sg * 0.35, 12.32), (c + sg * 0.8, 12.12), (c + sg * 1.3, 12.2), (c + sg * 1.75, 12.36)]
            for p0, p1 in zip(q, q[1:]):
                m.tube(PL, "#e9dfc6", (p0[0], o + 0.03, p0[1]), (p1[0], o + 0.03, p1[1]), 0.07, n=6)
        # bull's head: skull tapering to the muzzle, ears and horns
        hz = 12.42
        m.tube(P, "#131315", (c, o + 0.05, hz + 0.05), (c, o + 0.38, hz + 0.02), 0.24, 0.22, 8, True)
        m.tube(P, "#131315", (c, o + 0.34, hz + 0.05), (c, o + 0.62, hz - 0.36), 0.21, 0.12, 8, True)
        m.box(P, "#1c1c1f", c - 0.13, c + 0.13, o + 0.52, o + 0.7, hz - 0.46, hz - 0.28)
        for sg in (-1, 1):
            m.tube(P, "#131315", (c + sg * 0.18, o + 0.3, hz + 0.1), (c + sg * 0.42, o + 0.3, hz + 0.03), 0.07, 0.03, 6)
            m.tube(P, "#cfc8b4", (c + sg * 0.14, o + 0.34, hz + 0.18), (c + sg * 0.34, o + 0.42, hz + 0.24), 0.045, 0.035, 6)
            m.tube(P, "#cfc8b4", (c + sg * 0.34, o + 0.42, hz + 0.24), (c + sg * 0.36, o + 0.5, hz + 0.42), 0.035, 0.0, 6)
    # transom, screen and door
    m.box(PL, "#f2ead6", S - 0.05, L + 0.02, 0, o + 0.12, sp - 0.14, sp + 0.04, "FLRTD")
    a, b = c - ax, c + ax
    m.fq(P, "#16181a", a, b, 7.2, 8.9, 0.0)
    m.glass(a, b, 8.9, sp - 0.14, 0.0, True, "rb_shop")
    m.box(P, "#8f8c84", a, b, 0, o + 0.05, 7.2, 8.22, "FT")
    if not m.far:
        for u in (a + 0.05, a + 0.75, c - 0.62, c + 0.62, b - 0.75, b - 0.05):
            m.box(P, "#f2ead6", u - 0.05, u + 0.05, 0, 0.09, 8.22, sp - 0.14, "FLR")
        m.box(P, "#121214", c - 0.55, c + 0.55, 0.0, 0.05, 8.24, 10.1, "FLRT")
        for r in range(4):
            for q in range(3):
                m.glass(c - 0.42 + q * 0.29, c - 0.16 + q * 0.29, 8.75 + r * 0.32, 9.02 + r * 0.32, 0.055, r + q == 0, "rb_shop")
        for sg in (-1, 1):                                                 # carved brackets and pineapple finials
            u = c + sg * (ax + 0.36)
            m.box(PL, "#efe6cf", u - 0.26, u + 0.26, o, o + 0.16, 9.75, 10.2, "FLRTD")
            m.box(PL, "#efe6cf", u - 0.2, u + 0.2, o, o + 0.1, 9.5, 9.75, "FLRD")
            m.box(PL, "#efe6cf", u - 0.2, u + 0.2, o, o + 0.12, 11.35, 11.95, "FLRTD")
            u = S - 0.05 if sg < 0 else L - 0.25
            m.box(PL, "#efe6cf", u - 0.24, u + 0.24, 0, o + 0.36, top + 0.42, top + 0.72, "FLRTD")
            m.cyl(PL, "#efe6cf", u, 0.32, top + 0.72, top + 0.84, 0.1, 0.13, 8)
            m.cyl(PL, "#efe6cf", u, 0.32, top + 0.84, top + 1.06, 0.13, 0.2, 8)
            m.cyl(PL, "#efe6cf", u, 0.32, top + 1.06, top + 1.36, 0.2, 0.03, 8)
        # rain pipe at the join of the two parts
        m.cyl(P, "#1a1b1e", S - 0.12, 0.12, T + 0.1, E + 0.3, 0.055, n=6)


# ------------------------------------------------------------------------------------ B35 to B30: castle-side shops
def castle_shops(m):
    # --- B35: black and gold corner bar with a deep cream lobby
    L = on(m, (-1894.4, -87.6), (-1898.1, -93.0))
    col = "#6a4f3a"
    body(m, "B35", BR, col, 7.2, 14.0, inset=1.5, clip=None)
    m.wall(BR, col, 0, L, 11.9, 19.6, row(2, 0.4, L - 0.4, 12.6, 1.1, 2.0) + row(2, 0.4, L - 0.4, 15.6, 1.1, 1.8) + row(2, 0.4, L - 0.4, 17.95, 1.05, 1.05, nz=1),
           lintel=(BR, "#83503b"))
    m.box(BR, col, 0, L, -8.0, -0.3, 11.9, 19.6, "LRK")
    m.box(P, "#4a4b4f", 0, L, -8.0, 0, 19.55, 19.6, "T")
    m.box(BR, "#5a4032", 0, L, -0.3, 0.1, 19.25, 19.45, "FTDLR")
    m.box(PL, "#ded3b8", 0, L, -1.5, -0.12, 11.12, 11.2, "D")
    m.fq(PL, "#e4d8bc", 0, L, 7.3, 11.2, -1.45)
    m.box(P, BLACK, 0, L, -0.2, 0.16, 11.1, 11.75, "FLRD")
    m.box(P, BLACK, -0.04, L + 0.04, -0.2, 0.32, 11.75, 11.92, "FLRTD")
    for a in (0, L - 0.35):
        m.box(P, BLACK, a, a + 0.35, -1.45, 0.05, 7.3, 11.12, "FLR")
        m.fq(P, GOLD, a + 0.05, a + 0.09, 8.7, 10.9, 0.056)
        m.fq(P, GOLD, a + 0.26, a + 0.3, 8.7, 10.9, 0.056)
    m.fq(P, BLACK, 0.35, L - 0.35, 7.3, 8.95, -1.4)
    if not m.far:
        for z in (11.17, 11.68):
            m.fq(P, GOLD, 0.1, L - 0.1, z, z + 0.03, 0.165)
        m.text("WINE BAR", L / 2, 11.43, 0.36, 0.17, GOLD, L * 0.62)
        for sg in (-1, 1):
            m.fq(P, GOLD, L / 2 + sg * 2.45 - 0.2, L / 2 + sg * 2.45 + 0.2, 11.41, 11.45, 0.168)
        m.fq(P, "#101114", 3.6, 4.75, 7.6, 10.75, -1.38)                       # door with four lights
        for q in range(2):
            for r in range(2):
                m.glass(3.72 + q * 0.5, 4.14 + q * 0.5, 9.2 + r * 0.75, 9.85 + r * 0.75, -1.37, q + r == 0, "rb_shop")
        m.fq(P, "#8a4b1c", 3.6, 4.75, 10.82, 11.05, -1.38)
        m.fq(P, "#e8e6df", 1.75, 2.35, 9.0, 10.0, -1.38)                       # a framed menu, left blank
        m.glass(4.95, 6.0, 9.1, 10.9, -1.38, True, "rb_shop")
        m.glass(0.5, 1.5, 9.1, 10.9, -1.38, True, "rb_shop")
    m.box(P, "#6f6b63", 0.35, L - 0.35, -1.45, 0.0, 8.2, 8.36, "FT")
    m.chimney(L - 0.7, -3.0, 19.0, 21.4, 1.1, 0.7, "#6d4433", 3)

    pitch(m, [(-1904.5, -86.9), (-1922.3, -69.8), (-1918.9, -66.3), (-1903.0, -81.0)], 14.0, 1.7)

    # --- B34: barber's front with gilt columns and glass bricks, iron balcony, tall windows
    L = on(m, (-1890.5, -81.8), (-1894.4, -87.6))
    col = "#66523f"
    body(m, "B34", BR, col, 7.2, 20.9)
    wins = row(3, 0.3, L - 0.3, 12.05, 1.25, 2.75, arch=0.3, nx=2, nz=3, sill=None) + row(3, 0.3, L - 0.3, 15.75, 1.15, 1.9) + row(3, 0.3, L - 0.3, 18.6, 1.1, 1.35)
    m.wall(BR, col, 0, L, 11.6, 21.2, wins, lintel=(BR, "#7d5a44"))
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
        for u, c0 in ((0.14, "#ece8de"), (1.72, "#b7934a"), (5.05, "#b7934a"), (L - 0.16, "#b7934a")):
            m.cyl(P, c0, u, 0.04, G - 0.6, G + 0.3, 0.17, n=10)
            m.cyl(P, c0, u, 0.04, G + 0.3, 10.7, 0.12, 0.105, 10)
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
    m.shop(0, L, 8.3, 11.72, "#2d4c7c", [["w", 1.5], ["d", 1.0], ["a", 1.6]], fascia=0.62, text="CURIOS", tcol="#2b2a30", fcol="#7f93b4", th=0.36, stall=0.6, cornice=0.16)
    m.chimney(0.2, -4.0, 19.5, 22.0, 1.0, 0.8, "#6d4433", 4)

    # --- B32: pale pink bakery front, brown stock brick
    L = on(m, (-1885.6, -73.7), (-1888.1, -77.7))
    col = "#6e5a45"
    body(m, "B32", BR, col, 7.2, 19.6, low=(10.9, 1.0))
    m.wall(BR, col, 0, L, 11.5, 19.9, row(2, 0.4, L - 0.4, 12.15, 1.0, 1.95) + row(2, 0.4, L - 0.4, 15.2, 1.0, 1.85) + row(2, 0.4, L - 0.4, 17.9, 1.0, 1.2, nz=1),
           lintel=(BR, "#7f6049"))
    m.roof_u(TI, "#72472c", 0, L, -11.5, -0.4, 19.6, 1.5, (BR, col))
    pitch(m, [(-1895.7, -66.2), (-1904.7, -58.5), (-1907.2, -61.5), (-1898.4, -69.3)], 19.6, 1.3)
    m.box(BR, "#5e4c3b", 0, L, -0.3, 0.1, 19.65, 19.9, "FTDLR")
    m.shop(0, L, 8.3, 11.68, "#dccbbb", [["w", 2.6], ["d", 1.0]], fascia=0.62, text="BAKERY", tcol="#a8794f", th=0.32, stall=0.6, cornice=0.16)

    # --- B31: grey office front, private door on the left, red brick
    L = on(m, (-1883.3, -69.3), (-1885.6, -73.7))
    col = "#8f5741"
    body(m, "B31", BR, col, 7.2, 15.2, low=(10.3, 1.0))
    m.wall(BR, col, 0, L, 10.9, 16.4, row(2, 0.4, L - 0.4, 11.75, 1.1, 1.75) + row(2, 0.4, L - 0.4, 14.3, 1.05, 1.4), lintel=(BR, "#9c5f45"))
    pitch(m, [(-1893.1, -62.5), (-1902.0, -55.0), (-1904.7, -58.5), (-1895.7, -66.2)], 15.2, 1.5)
    m.box(BR, "#7f4c39", 0, L, -0.3, 0.12, 16.15, 16.4, "FTDLR")
    m.roof_u(TI, "#72472c", 0, L, -8.0, 0.0, 16.4, 1.9, (BR, col))
    m.shop(0, L, 8.27, 11.05, "#e6e3dc", [["p", 1.0], ["w", 3.2]], fascia=0.6, text="ACCOUNTANTS", tcol="#f4f2ec", fcol="#8d8d8f", scol="#8d8d8f", th=0.3, stall=0.65, transom=0.0, cornice=0.14)
    m.chimney(0.1, -4.0, 16.8, 19.6, 1.1, 0.8, "#7a4636", 4)

    # --- B30: cream painted brick over a black hairdresser's front
    L = on(m, (-1881.0, -65.5), (-1883.3, -69.3))
    col = "#ead9c2"
    body(m, "B30", BR, "#7f5b47", 7.2, 15.6, low=(10.4, 1.0))
    m.wall(PL, col, 0, L, 11.0, 16.7, row(2, 0.3, L - 0.3, 11.65, 1.0, 1.85, nx=2, nz=2) + row(2, 0.3, L - 0.3, 14.35, 1.0, 1.5))
    m.box(PL, "#d8cbad", 0, L, -0.3, 0.12, 16.5, 16.7, "FTDLR")
    m.roof_u(TI, "#72472c", 0, L, -7.5, 0.0, 16.7, 1.7, (PL, col))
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


# ------------------------------------------------------------------------------------ B29: leaning timber house
def timber_house(m):
    L = on(m, (-1876.9, -58.3), (-1881.0, -65.5))           # 8.29 m
    buff, G = "#cdb78f", 8.08
    body(m, "B29", BR, "#7a5540", 7.0, 12.9, inset=0.75, low=(10.4, 1.4))
    o, J, E = 0.14, 10.5, 13.35
    # upper floor: dark posts, buff panels, four leaded lights standing out as shallow oriels
    m.wall(PL, buff, 0, L, J, E, [], o=o, thick=1.0)
    n = 11
    studs(m, [0.09 + (L - 0.18) * k / n for k in range(n + 1)], J, E, o, 0.15, "#2c241f")
    for z, t in ((J + 0.1, 0.22), (11.6, 0.14), (E - 0.12, 0.26)):
        rail(m, 0, L, z, o, t, "#2c241f")
    for u in (1.0, 2.95, 5.25, 7.2):
        a, b, c, d = u - 0.55, u + 0.55, 11.82, 13.05
        if m.far:
            m.glass(a, b, c, d, o + 0.06)
            continue
        m.box(P, "#2c241f", a - 0.08, b + 0.08, o, o + 0.24, c - 0.08, d + 0.1, "LRTD")
        m.sash(dict(kind="lead", nx=1, frame="#2c241f", ft=0.08), a - 0.06, b + 0.06, c, d + 0.04, o + 0.18)
        m.box(P, "#3b332c", a - 0.1, b + 0.1, o, o + 0.4, c - 0.32, c - 0.06, "FLRTD")     # flower box
    jetty(m, L, J, -0.8, o, "#2c241f")
    if not m.far:                                          # bracketed eaves board
        m.dentils("#231d19", 0, L, 0.42, 0.1, 0.16, o, o + 0.32, E - 0.02)
    m.box(P, "#231d19", -0.1, L + 0.1, o - 0.2, o + 0.36, E + 0.14, E + 0.3, "FLRTD")
    # two gables of different size, the nearer (right) one bigger
    for a, b, A in ((0.0, 3.55, 16.0), (3.55, L, 16.95)):
        w = b - a
        z = E + 0.3
        m.plate(PL, buff, [(a, z), (b, z), ((a + b) / 2, A)], o - 0.3, o - 0.05, False)
        k = (A - z) / (w / 2)
        x = 0.18
        m.bar(P, "#2c241f", (a - x, z - x * k), ((a + b) / 2, A), 0.16, o - 0.3, o + 0.12)
        m.bar(P, "#2c241f", ((a + b) / 2, A), (b + x, z - x * k), 0.16, o - 0.3, o + 0.12)
        uc = (a + b) / 2
        if not m.far:
            m.sash(dict(kind="lead", nx=0, frame="#2c241f"), uc - 0.33, uc + 0.33, z + 0.95, z + 1.75, o - 0.04)
        m.roof_o(TI, "#6e4a38", a, b, -7.5, o + 0.08, z, A - z, over=0.18, back=(PL, buff))
    # black boarded flank above the lower part of the cream house
    m.box(BD, "#2a2a28", L, L + 0.06, -4.5, o, J - 0.1, E + 0.35, "FR")
    m.box(BD, "#2a2a28", -0.06, 0, -4.5, o, J - 0.1, E + 0.35, "FL")
    m.box(P, LEAD, L - 0.15, L + 0.16, -4.5, o + 0.3, E + 0.3, E + 0.42, "FRT")
    # sage green tearoom front set back under the jetty
    m.shop(0, L, G, J - 0.12, "#a7b18a", [["w", 2.6], ["d", 1.05], ["w", 3.0]], fascia=0.32, o=-0.55, cornice=0.08, stall=0.5, transom=0.0, scol="#d8d6bd")
    if not m.far:
        m.cyl(P, "#17181a", L - 0.3, o + 0.32, J - 0.1, E + 0.15, 0.05, n=6)
        m.tube(P, "#17181a", (L - 0.3, o + 0.32, J - 0.1), (L - 0.15, -0.4, 10.0), 0.05, n=6)
        m.cyl(P, "#17181a", L - 0.15, -0.4, 7.6, 10.0, 0.05, n=6)
    m.chimney(L * 0.45, -6.8, 15.0, 18.2, 1.3, 0.8, "#7a4a38", 3)


# ------------------------------------------------------------------------------------ B28: white weatherboard house
def weatherboard(m):
    L = on(m, (-1874.3, -52.9), (-1876.9, -58.3))
    white = "#f0eee7"
    body(m, "B28", BR, "#7d5642", 7.0, 15.8, inset=0.45, low=(10.3, 1.0))
    m.wall(BD, white, 0, L, 10.7, 16.7, row(3, 0.2, L - 0.2, 11.85, 0.95, 1.75) + row(3, 0.2, L - 0.2, 14.5, 0.95, 1.6), rev=0.06)
    if not m.far:                                          # board edges
        for k in range(26):
            z = 10.95 + k * 0.22
            gaps = [(x["u"] - 0.52, x["u"] + 0.52) for x in row(3, 0.2, L - 0.2, 0, 0, 0)] if 11.72 < z < 13.62 or 14.38 < z < 16.12 else []
            x = 0.0
            for a, b in gaps + [(L, L)]:
                m.fq(P, "#c3c4bf", x, a, z, z + 0.022, 0.008)
                x = b
    for u in (0.08, L - 0.08):
        m.box(P, white, u - 0.09, u + 0.09, 0, 0.05, 10.7, 16.6, "FLR")
    m.box(P, white, 0, L, 0, 0.22, 16.55, 16.72, "FD")
    m.dentils(white, 0, L, 0.3, 0.14, 0.13, 0, 0.36, 16.72)
    m.box(P, white, -0.12, L + 0.12, -0.5, 0.46, 16.85, 17.1, "FLRTD")
    # brick attic storey behind, with a long strip of casements
    at = "#80523c"
    m.box(BR, at, 0, L, -8.0, -0.35, 15.8, 19.45, "LRK")
    m.wall(BR, at, 0, L, 17.05, 19.45, row(4, 0.3, L - 0.3, 17.85, 1.2, 1.1, kind="case", nx=1, nz=1, sill=WHITE), o=-0.35, ends=False)
    m.box(P, WHITE, -0.05, L + 0.05, -0.5, -0.15, 19.2, 19.42, "FLRTD")
    m.box(P, "#4a4b4f", 0, L, -8.0, -0.35, 19.4, 19.45, "T")
    m.shop(0, L, 8.0, 10.95, "#c3cda6", [["w", 2.0], ["d", 1.0], ["w", 2.0]], fascia=0.62, text="TEAS & CAKES", tcol="#4d5a3a", th=0.28, stall=0.5, transom=0.0)
    m.hang(0.7, 11.75, 0.85, 0.6, "#efeae0", "TEAS", "#8a3b52", th=0.2)


# ------------------------------------------------------------------------------------ B11: the stone front
def stone_front(m):
    L = on(m, (-1900.9, -117.8), (-1896.3, -110.1))         # 8.97 m
    stone, dress = "#c0a67c", "#cdba94"
    G, C1, C2 = 8.15, 12.35, 16.2
    # B owns the mapped footprint: two storeys for the first 13 m, a lower flat part behind for A's tower to stand on
    body(m, "B11", BR, "#7a5442", 6.0, 14.2, inset=0.75, clip=13.0)
    body(m, "B11", BR, "#7a5442", 5.6, 11.6, inset=12.9)
    m.roof_o(SL, "#4e5157", 0.2, L - 0.2, -12.9, -0.6, 14.2, 3.3, over=0.15, back=(BR, "#7a5442"))
    # the shop floor: channelled stone, grey polished base, a round-headed window either side of the door
    AW = dict(kind="case", frame="#4a2c20", arch=0.78, nx=2, nz=2, rev=0.3, sill="#bfb394")
    wins = [dict(u=1.7, z=9.35, w=1.7, h=1.95, **AW), dict(u=6.85, z=9.35, w=1.7, h=1.95, **AW), dict(u=4.2, z=8.3, w=1.3, h=2.75, arch=0.0, kind=None, rev=0.5, sill=None)]
    m.wall(ST, stone, 0, L, G - 1.3, C1, wins, thick=6.0)
    if m.far:
        m.fq(P, "#2a1a14", 3.55, 4.85, 8.2, 11.05, 0.02)
        for u in (1.7, 6.85):
            m.glass(u - 0.8, u + 0.8, 9.4, 11.2, 0.03)
    else:
        for k in range(8):                                  # channels in the stonework
            z = 9.2 + k * 0.36
            gaps = [(0.85, 2.55), (3.2, 5.2), (6.0, 7.7)] if z < 11.0 else [(1.1, 2.3), (3.2, 5.2), (6.25, 7.45)]
            if z > 11.35:
                gaps = [(3.2, 5.2)]
            x = 0.0
            for a, b in gaps + [(L, L)]:
                m.fq(P, "#8d7a4e", x, a, z, z + 0.035, 0.006)
                x = b
        m.fq(P, "#2a1a14", 3.55, 4.85, 8.2, 11.05, -0.48)                       # panelled double door with a fanlight
        m.box(P, "#1c110d", 4.18, 4.22, -0.48, -0.45, 8.3, 10.3, "FLR")
        for ua, ub in ((3.68, 4.1), (4.3, 4.72)):
            for za, zb in ((8.5, 9.2), (9.35, 10.2)):
                m.fq(P, "#3b2519", ua, ub, za, zb, -0.47)
        m.glass(3.65, 4.75, 10.4, 10.98, -0.46, True)
        # keystones and swags over the windows, on carved brackets
        for u in (1.7, 6.85):
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.22, 11.1, 11.75, "FLRTD")
            for sg in (-1, 1):
                q = [(u + sg * 0.2, 11.55), (u + sg * 0.55, 11.38), (u + sg * 0.95, 11.5), (u + sg * 1.12, 11.72)]
                for p0, p1 in zip(q, q[1:]):
                    m.tube(ST, dress, (p0[0], 0.06, p0[1]), (p1[0], 0.06, p1[1]), 0.1, 0.09, 6)
                m.box(ST, dress, u + sg * 1.2 - 0.14, u + sg * 1.2 + 0.14, 0, 0.26, 11.7, C1, "FLRD")
                m.box(ST, dress, u + sg * 1.2 - 0.1, u + sg * 1.2 + 0.1, 0, 0.16, 11.35, 11.7, "FLRD")
        # hooded doorway: columns, brackets and a round canopy
        for sg in (-1, 1):
            u = 4.2 + sg * 0.9
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.3, G - 1.0, 8.9, "FLRT")
            m.cyl(ST, dress, u, 0.16, 8.9, 10.3, 0.12, 0.1, 8)
            m.box(ST, dress, u - 0.18, u + 0.18, 0, 0.34, 10.3, 10.45, "FLRTD")
            m.box(ST, dress, u - 0.15, u + 0.15, 0, 0.62, 10.45, 10.8, "FLRTD")
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.85, 10.8, 10.95, "FLRTD")
        N = 10
        for k in range(N):
            t0, t1 = math.pi * k / N, math.pi * (k + 1) / N
            def pt(t, r):
                return (4.2 + r * math.cos(t), 10.95 + r * 0.95 * math.sin(t))
            a, b, c, d = pt(t0, 0.78), pt(t1, 0.78), pt(t0, 1.1), pt(t1, 1.1)
            m.face([(c[0], 0.85, c[1]), (d[0], 0.85, d[1]), (b[0], 0.85, b[1]), (a[0], 0.85, a[1])], ST, dress)
            m.face([(c[0], 0, c[1]), (d[0], 0, d[1]), (d[0], 0.85, d[1]), (c[0], 0.85, c[1])], ST, dress)
            m.face([(a[0], 0.85, a[1]), (b[0], 0.85, b[1]), (b[0], 0, b[1]), (a[0], 0, a[1])], ST, stone)
    for a, b in ((0, 3.2), (5.2, L)):
        m.box(P, "#3b4142", a, b, 0, 0.12, G - 1.3, 8.88, "FLRT")                 # polished granite base
        m.box(ST, dress, a, b, 0, 0.1, 8.88, 8.98, "FLRTD")
    m.box(P, "#8b8778", 3.4, 5.0, 0, 0.25, 7.2, 8.24, "FLRT")

    # main cornice and the storey over it: the middle swells forward as a shallow bow
    ub0, ub1, dep = 2.1, 6.9, 0.55
    NB = 3 if m.far else 8

    def bow(z0, z1, ex, surf, col, faces="FTD"):
        pts = []
        for k in range(NB + 1):
            t = -1 + 2 * k / NB
            pts.append(((ub0 + ub1) / 2 + (ub1 - ub0) / 2 * t, dep * (1 - t * t) + ex))
        pts = [(0 - (0.05 if ex > 0.05 else 0), ex)] + pts + [(L + (0.05 if ex > 0.05 else 0), ex)]
        for p0, p1 in zip(pts, pts[1:]):
            if p1[0] - p0[0] < 1e-4:
                continue
            if "F" in faces:
                m.face([(p0[0], p0[1], z0), (p1[0], p1[1], z0), (p1[0], p1[1], z1), (p0[0], p0[1], z1)], surf, col)
            if "T" in faces:
                m.face([(p0[0], p0[1], z1), (p1[0], p1[1], z1), (p1[0], -0.3, z1), (p0[0], -0.3, z1)], surf, col)
            if "D" in faces:
                m.face([(p0[0], -0.3, z0), (p1[0], -0.3, z0), (p1[0], p1[1], z0), (p0[0], p0[1], z0)], surf, col)
        return pts

    for z0, z1, ex in ((C1, C1 + 0.16, 0.12), (C1 + 0.16, C1 + 0.32, 0.34), (C1 + 0.32, C1 + 0.42, 0.46)):
        bow(z0, z1, ex, ST, dress if ex > 0.2 else stone)
        m.box(ST, dress, 0, L, -0.3, ex, z0, z1, "LR")
    zb = C1 + 0.42
    bow(zb, zb + 0.45, 0.0, ST, stone, "F")
    pts = bow(C2 - 0.55, C2, 0.0, ST, stone, "FD")
    # mullioned windows round the bow, one narrow light in each flank, slim pilasters between
    z0, z1 = zb + 0.45, C2 - 0.55
    for p0, p1 in zip(pts, pts[1:]):
        flat = abs(p1[1] - p0[1]) < 1e-6
        w = p1[0] - p0[0]
        n2 = 3 if flat else 1
        for q in range(n2):
            a = [p0[j] + (p1[j] - p0[j]) * q / n2 for j in range(2)]
            b = [p0[j] + (p1[j] - p0[j]) * (q + 1) / n2 for j in range(2)]
            if flat and q != 1:
                m.face([(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], ST, stone)
                continue
            m.win += 1
            k = float(m.win)
            m.face([(a[0], a[1] - 0.12, z0), (b[0], b[1] - 0.12, z0), (b[0], b[1] - 0.12, z1), (a[0], a[1] - 0.12, z1)], "rb_glass", "#000000",
                   [(k + 0.02, 0), (k + 0.98, 0), (k + 0.98, 1), (k + 0.02, 1)])
            if m.far:
                continue
            zt = z0 + (z1 - z0) * 0.62
            m.face([(a[0], a[1] - 0.02, zt), (b[0], b[1] - 0.02, zt), (b[0], b[1] - 0.02, zt + 0.12), (a[0], a[1] - 0.02, zt + 0.12)], ST, dress)
            for r in (0.22, 0.42, 0.8):
                z = z0 + (z1 - z0) * r
                m.face([(a[0], a[1] - 0.1, z), (b[0], b[1] - 0.1, z), (b[0], b[1] - 0.1, z + 0.035), (a[0], a[1] - 0.1, z + 0.035)], P, "#3a2a20")
            mu = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 0.1)
            m.box(P, "#3a2a20", mu[0] - 0.02, mu[0] + 0.02, mu[1], mu[1] + 0.02, z0, z1, "FLR")
        if not m.far:
            for q in (p0, p1):
                if 0.1 < q[0] < L - 0.1:
                    m.box(ST, dress, q[0] - 0.08, q[0] + 0.08, q[1] - 0.14, q[1] + 0.05, z0, z1, "FLR")
    for a, b in ((0.0, 0.35), (L - 0.35, L)):
        m.box(ST, dress, a, b, -0.3, 0.1, zb, C2, "FLR")
    m.wall(ST, stone, 0, L, C1, C2, [], o=-0.35, thick=6.0)
    for z0, z1, ex in ((C2, C2 + 0.15, 0.1), (C2 + 0.15, C2 + 0.32, 0.36)):
        bow(z0, z1, ex, ST, dress)
        m.box(ST, dress, 0, L, -0.3, ex, z0, z1, "LR")
    m.box(ST, stone, 0, L, -0.35, 0.02, C2 + 0.32, C2 + 1.0, "FLRTK")
    m.box(ST, dress, -0.03, L + 0.03, -0.4, 0.08, C2 + 1.0, C2 + 1.12, "FLRTDK")
    # tall shaped gable: side scrolls, niche, segmental head
    c, z = 3.9, C2 + 1.12
    out = [(c - 2.3, z), (c + 2.3, z), (c + 2.15, z + 0.6), (c + 1.65, z + 1.0), (c + 1.4, z + 1.55), (c + 1.35, z + 3.0), (c - 1.35, z + 3.0), (c - 1.4, z + 1.55), (c - 1.65, z + 1.0), (c - 2.15, z + 0.6)]
    m.plate(ST, stone, out, -0.7, 0.0)
    m.face([(u, -0.7, v) for u, v in reversed(out)], ST, stone)
    m.box(ST, dress, c - 1.55, c + 1.55, -0.85, 0.15, z + 3.0, z + 3.2, "FLRTDK")
    head = [(c + 1.5 * math.cos(math.pi * k / 8), z + 3.2 + 0.55 * math.sin(math.pi * k / 8)) for k in range(9)]
    m.plate(ST, dress, head, -0.7, 0.05)
    m.face([(u, -0.7, v) for u, v in reversed(head)], ST, dress)
    if not m.far:
        nic = [(c - 0.45, z + 0.9), (c + 0.45, z + 0.9), (c + 0.45, z + 2.1), (c + 0.32, z + 2.42), (c, z + 2.56), (c - 0.32, z + 2.42), (c - 0.45, z + 2.1)]
        m.face([(u, 0.012, v) for u, v in nic], P, "#77643c")
        m.face([(c + (u - c) * 0.8, 0.02, z + 1.72 + (v - z - 1.72) * 0.84) for u, v in nic], P, "#4c4230")
        for sg in (-1, 1):
            m.box(ST, dress, c + sg * 1.05 - 0.15, c + sg * 1.05 + 0.15, 0, 0.1, z + 0.5, z + 3.0, "FLRTD")
    # green-domed stone turret near the right-hand end of the front
    u, o2, zt = L - 1.35, -1.6, C2 + 0.6
    m.cyl(ST, stone, u, o2, 13.5, zt + 1.0, 0.95, 0.95, 8)
    m.cyl(ST, dress, u, o2, zt + 1.0, zt + 1.2, 1.08, 1.08, 8, True)
    m.cyl(P, "#3a3a38", u, o2, zt + 1.2, zt + 2.2, 0.5, 0.5, 8)
    for k in range(8):
        t = math.pi / 8 + 2 * math.pi * k / 8
        if not m.far:
            m.cyl(P, "#e8e0cc", u + 0.78 * math.cos(t), o2 + 0.78 * math.sin(t), zt + 1.2, zt + 2.2, 0.085, 0.085, 5)
    m.cyl(P, "#e8e0cc", u, o2, zt + 2.2, zt + 2.4, 1.05, 1.1, 8, True)
    q = [(0.98, 0.0), (0.9, 0.35), (0.68, 0.68), (0.36, 0.9), (0.08, 1.0)]
    for (r0, h0), (r1, h1) in zip(q, q[1:]):
        m.cyl(P, "#6f9f88", u, o2, zt + 2.4 + h0, zt + 2.4 + h1, r0, r1, 6 if m.far else 10)
    m.cyl(P, "#6f9f88", u, o2, zt + 3.4, zt + 4.1, 0.06, 0.03, 6)


# ------------------------------------------------------------------------------------ B42 B12 B13: guildhall side
def guild_side(m):
    # --- B42: narrow yellow bookshop
    L = on(m, (-1882.1, -81.9), (-1879.1, -76.8))
    col = "#96604a"
    body(m, "B42", BR, col, 5.2, 12.4, low=(10.8, 1.0))
    m.wall(BR, col, 0, L, 11.3, 17.0, row(3, 0.2, L - 0.2, 12.1, 0.95, 1.9) + row(3, 0.2, L - 0.2, 15.0, 0.95, 1.4), lintel=(BR, "#a4583e"))
    m.box(BR, col, 0, L, -9.0, -0.3, 12.0, 17.0, "LRK")
    pitch(m, [(-1868.0, -88.8), (-1838.7, -102.3), (-1831.7, -99.7), (-1864.4, -84.0)], 12.4, 1.9, SL, "#4e5157")
    m.box(BR, "#875340", 0, L, -0.3, 0.12, 16.75, 17.0, "FTDLR")
    m.roof_u(SL, "#4e5157", 0, L, -9.0, 0.0, 17.0, 1.6, (BR, col))
    m.shop(0, L, 8.3, 11.6, "#d6b45e", [["w", 1.7], ["d", 0.9], ["w", 1.7]], fascia=0.6, text="BOOKS", tcol="#7c6426", th=0.34, stall=0.6, cornice=0.2, transom=0.7)
    m.hang(1.2, 12.85, 1.15, 0.72, "#2f4a2c", "BOOKS", "#d3a548", oval=True, th=0.24)
    m.cyl(P, "#17181a", 0.08, 0.09, 8.0, 16.7, 0.05, n=6)

    # --- B12: brown brick over a black colonnade; the shop glass stands back behind a fat Tuscan column
    L = on(m, (-1879.1, -76.8), (-1874.2, -69.4))
    col, K = "#8c6a50", "#1d2122"
    body(m, "B12", BR, col, 6.4, 14.4, inset=1.5)
    m.box(BR, col, 0, L, -9.0, -0.3, 11.5, 17.2, "LRK")
    st = "#cdb98e"
    m.wall(BR, col, 0, L, 12.35, 17.2, row(4, 0.3, L - 0.3, 12.95, 1.0, 1.85, frame="#e6dcc0") + row(4, 0.3, L - 0.3, 15.5, 1.0, 1.2, frame="#e6dcc0", nz=1), lintel=(BR, "#9a6a4e"))
    m.box(P, st, 0, L, 0, 0.2, 16.75, 16.95, "FD")
    m.dentils(st, 0, L, 0.45, 0.18, 0.15, 0, 0.36, 16.95)
    m.box(P, st, -0.02, L + 0.02, -0.3, 0.46, 17.1, 17.3, "FTDLR")
    m.roof_u(SL, "#4e5157", 0, L, -9.0, 0.1, 17.3, 1.5, (BR, col))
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
        m.box(P, K, u - 0.36, u + 0.36, -0.75, -0.03, G - 0.4, G + 0.32, "FLRTK")
        m.cyl(P, K, u, -0.39, G + 0.32, G + 0.42, 0.34, 0.3, 14)
        m.cyl(P, K, u, -0.39, G + 0.42, 10.62, 0.27, 0.225, 20)
        m.cyl(P, K, u, -0.39, 10.62, 10.76, 0.23, 0.33, 14)
        m.box(P, K, u - 0.36, u + 0.36, -0.75, -0.03, 10.76, 11.02, "FLRDK")
    g = -1.35
    m.fq(P, K, 0.6, L - 0.6, 7.2, 8.75, g + 0.03)
    m.glass(0.6, L - 0.6, 8.75, 11.0, g, True, "rb_shop")
    if not m.far:
        for k in range(6):
            u = 0.6 + (L - 1.2) * k / 5
            m.box(P, K, u - 0.05, u + 0.05, g, g + 0.08, 8.3, 11.0, "FLR")
        m.box(P, K, 0.6, L - 0.6, g, g + 0.07, 10.2, 10.3, "FTD")
        m.box(P, K, 0.6, L - 0.6, g, g + 0.1, 8.72, 8.8, "FTD")
        m.text("PIZZERIA", 6.6, 11.48, 0.34, 0.1, GOLD, 2.2)
    m.chimney(0.4, -5.0, 17.5, 20.4, 0.9, 0.9, "#7a5540", 3)

    # --- B13: long red brick front in three bays of three tall sashes, the first under a pediment
    L = on(m, (-1872.3, -70.3), (-1859.6, -49.6))
    col, trim = "#8a503c", "#d9cba6"
    body(m, "B13", BR, col, 6.0, 15.2, low=(10.3, 1.0))
    E, B = 16.1, L / 3
    wins, piers = [], []
    for k in range(3):
        c = B * (k + 0.5)
        wins += [dict(u=c + d, z=12.75, w=1.15, h=2.65, nx=2, nz=3, frame=WHITE, sill="#d8cdb0") for d in (-2.15, 0, 2.15)]
    m.wall(BR, col, 0, L, 12.0, E, wins, lintel=(BR, "#a05a40"))
    for k in range(3):
        c = B * (k + 0.5)
        if not m.far:
            for d in (-2.15, 0, 2.15):
                m.box(P, trim, c + d - 0.13, c + d + 0.13, 0, 0.1, 15.38, 15.78, "FLRTD")
        m.box(ST, "#cdbb90", c - 0.55, c + 0.55, 0, 0.14, 12.15, 12.62, "FLRTD")
    for u in (0.35, B, 2 * B, L - 0.35):
        for d in ((-0.45, 0.45) if 1 < u < L - 1 else (0,)):
            m.box(BR, "#96583f", u + d - 0.3, u + d + 0.3, 0, 0.14, 12.1, E, "FLR")
    m.box(P, trim, 0, L, 0, 0.2, E - 0.25, E, "FD")
    m.dentils(trim, 0, L, 0.55, 0.22, 0.2, 0, 0.5, E)
    m.box(P, trim, -0.05, L + 0.05, -0.3, 0.6, E + 0.2, E + 0.42, "FTDLR")
    # parapet over the two far bays, pediment over the first
    m.box(BR, col, B + 0.2, L, -0.35, 0.02, E + 0.42, E + 1.35, "FLRTK")
    m.box(P, trim, B + 0.15, L + 0.04, -0.4, 0.12, E + 1.35, E + 1.5, "FLRTDK")
    for u in (2 * B, L - 0.4):
        m.box(BR, "#96583f", u - 0.45, u + 0.45, -0.35, 0.12, E + 0.42, E + 1.35, "FLR")
    zp, Ap = E + 0.42, E + 2.95
    m.plate(BR, col, [(0.15, zp), (B + 0.1, zp), (B / 2 + 0.1, Ap - 0.1)], -0.3, 0.05, False)
    for p0, p1 in (((-0.1, zp + 0.02), (B / 2 + 0.1, Ap)), ((B / 2 + 0.1, Ap), (B + 0.3, zp + 0.02))):
        m.bar(P, trim, p0, p1, 0.24, -0.3, 0.62)
        if not m.far:                                      # sloping modillions
            n = 7
            for k in range(n):
                t = (k + 0.6) / n
                a, z = p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t - 0.24
                m.box(P, trim, a - 0.11, a + 0.11, 0, 0.5, z - 0.1, z + 0.1, "FLRD")
    m.roof_o(SL, "#54504d", 0.1, B + 0.1, -8.0, 0.5, zp, Ap - zp + 0.12, over=0.12, back=(BR, col))
    if not m.far:                                          # carved wreath round an oval
        ring = [(B / 2 + 0.1 + 0.42 * math.cos(2 * math.pi * k / 12), zp + 1.0 + 0.58 * math.sin(2 * math.pi * k / 12)) for k in range(13)]
        for p0, p1 in zip(ring, ring[1:]):
            m.tube(ST, "#cdbb90", (p0[0], 0.08, p0[1]), (p1[0], 0.08, p1[1]), 0.1, n=5)
        m.face([(u, 0.06, z) for u, z in ring[:-1]], P, "#d9cba6")
        for sg in (-1, 1):
            q = [(B / 2 + 0.1 + sg * 0.55, zp + 0.5), (B / 2 + 0.1 + sg * 1.2, zp + 0.3), (B / 2 + 0.1 + sg * 1.75, zp + 0.42)]
            for p0, p1 in zip(q, q[1:]):
                m.tube(BR, "#a05a40", (p0[0], 0.08, p0[1]), (p1[0], 0.08, p1[1]), 0.12, 0.09, 6)
    m.roof_u(SL, "#4e5157", B + 0.2, L, -10.0, -0.6, E + 0.3, 2.1, (BR, col))
    m.chimney(B + 0.6, -5.0, 17.5, 20.6, 1.3, 0.8, "#6d5442", 4)
    m.chimney(L - 0.6, -5.0, 17.5, 20.9, 0.9, 1.6, "#7a5540", 5)
    # one white shopfront right across, bay by bay
    w = "#edeae2"
    zc = 12.1
    m.box(P, w, 0, L, -0.3, 0.16, 11.3, 11.92, "FLRD")
    m.box(P, w, -0.03, L + 0.03, -0.3, 0.38, 11.92, zc, "FLRTD")
    if not m.far:
        m.text("FURNITURE", B * 0.5, 11.62, 0.32, 0.165, "#3a342b", 3.4)
    for k in range(4):
        u = min(max(k * B, 0.3), L - 0.3)
        m.box(P, w, u - 0.3, u + 0.3, -0.3, 0.14, 7.0, 11.3, "FLR")
        m.box(P, w, u - 0.34, u + 0.34, 0, 0.18, 7.0, 8.5, "FLRT")
        m.box(P, w, u - 0.2, u + 0.2, 0, 0.26, 10.75, 11.3, "FLRD")
        m.box(P, w, u - 0.14, u + 0.14, 0, 0.2, 10.4, 10.75, "FLRD")
    IR = "#33383a"
    for k in range(3):
        a, b = k * B + (0.6 if k == 0 else 0.3), (k + 1) * B - (0.6 if k == 2 else 0.3)
        z0 = 8.08 - 0.1 * k
        m.fq(P, "#2a2c2d", a, b, 11.12, 11.3, 0.02)
        if m.far:
            m.glass(a, b, z0 + 0.45, 11.12, -0.05, True, "rb_shop")
            m.fq(P, "#4a4b49", a, b, 7.0, z0 + 0.45, -0.02)
            continue
        m.fq(P, "#1c1d1e", a, b, 7.0, 11.3, -0.29)
        parts = [(a, a + (b - a) * 0.38, "g"), (a + (b - a) * 0.38, a + (b - a) * 0.62, "d"), (a + (b - a) * 0.62, b, "g")] if k == 0 else [(a, b, "g")]
        for q0, q1, kind in parts:
            if kind == "d":
                m.glass(q0 + 0.12, q1 - 0.12, z0 + 0.25, 11.0, -0.27, True, "rb_shop")
                for u in (q0 + 0.06, (q0 + q1) / 2, q1 - 0.06):
                    m.box(P, IR, u - 0.05, u + 0.05, -0.28, -0.2, 7.2, 11.12, "FLR")
                continue
            m.box(P, "#55544f", q0, q1, -0.29, 0.05, 7.0, z0 + 0.42, "FLRT")
            m.glass(q0, q1, z0 + 0.42, 11.12, -0.05, True, "rb_shop")
            n = 3 if k else 1
            for r in range(n + 1):
                u = q0 + (q1 - q0) * r / n
                m.box(P, IR, u - 0.035, u + 0.035, -0.05, 0.03, z0 + 0.42, 11.12, "FLR")
            m.box(P, IR, q0, q1, -0.05, 0.03, 10.35, 10.41, "FTD")
            n = int((q1 - q0) / 0.34)
            for r in range(1, n):
                u = q0 + (q1 - q0) * r / n
                m.fq(P, IR, u - 0.013, u + 0.013, 10.41, 11.12, -0.04)
            m.fq(P, IR, q0, q1, 10.75, 10.776, -0.04)


MODELS = [("rb_gables", [b567, gables]), ("rb_bull", [bull]), ("rb_castle", [castle_shops, timber_house, weatherboard]),
          ("rb_stone", [stone_front]), ("rb_guild", [guild_side])]

try:
    lines = []
    parts = []
    for name, fns in MODELS:
        m = Mesh()
        for f in fns:
            t0 = m.tris()
            f(m)
            parts.append("   %s: %d tris" % (f.__name__, m.tris() - t0))
        lines += rb_common.export(name, [(name, m)], ORIGIN)
    far = []
    for name, fns in MODELS:
        m = Mesh(far=True)
        for f in fns:
            f(m)
        far.append((name + "_far", m))
    lines += rb_common.export("rb_far", far, ORIGIN)
    with open(LOG, "w") as f:
        f.write("\n".join(lines + parts) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")
