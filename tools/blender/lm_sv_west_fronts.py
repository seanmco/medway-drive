# Rochester High Street, west half, corrected against a Street View survey of December 2026 (looked at only): the brick
# terrace B5 to B7, the three gabled houses B38 to B40, the Royal Victoria and Bull Hotel B36 with its open carriage way,
# the bar B35 and the stone front B11. Outlines and the drawing kit are those of lm_roch_b.py and rb_common.py.
# Shapes were judged by eye; sizes come from the map outlines, the tile heights and counted proportions.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_west_fronts.py    (log: tools/blender/sv_west_fronts.log)
import math, os, random, sys, traceback

HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE_)
import bpy
import rb_common
# lm_roch_b.py builds its models when it is run: take only its outlines and helpers
SRC = open(os.path.join(HERE_, "lm_roch_b.py"), encoding="utf-8").read().split("\nMODELS = [")[0]
exec(compile(SRC, "lm_roch_b.py", "exec"))
# the castle side without the bar B35, which is drawn anew here: rb_castle holds both, so sw_castle takes its place
_a = SRC.index("def castle_shops(m):")
_b = SRC.index("    # --- B34", _a)
exec(compile("def castle_rest(m):\n" + SRC[_b:SRC.index("\ndef ", _b)], "lm_roch_b.py", "exec"))

LOG = os.path.join(HERE_, "sv_west_fronts.log")


class M2(Mesh):
    """rb_common.Mesh with heavier lettering and a few shapes of its own."""
    bold = 0.0

    def _glyphs(self, s, extrude=0.0, res=2):
        if not self.bold:
            return Mesh._glyphs(self, s, extrude, res)
        key = (s, extrude, res, self.bold)
        if key not in Mesh._cache:
            cu = bpy.data.curves.new("t", "FONT")
            cu.body, cu.size, cu.resolution_u, cu.extrude, cu.fill_mode, cu.offset = s, 1.0, 4, extrude, "FRONT", self.bold
            cu.space_character = 1.12
            ob = bpy.data.objects.new("t", cu)
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.update()
            me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            polys = [[tuple(me.vertices[k].co) for k in p.vertices] for p in me.polygons if p.area > 1e-7]
            bpy.data.objects.remove(ob, do_unlink=True)
            xs, ys = [v[0] for p in polys for v in p], [v[1] for p in polys for v in p]
            Mesh._cache[key] = (polys, min(xs), max(xs), min(ys), max(ys))
        return Mesh._cache[key]

    def leaves(self, at, o, n, seed):
        """Small leaves and dried flowers in clumps: at = (u, z, radius)."""
        rnd = random.Random(seed)
        for u, z, r in at:
            for k in range(n):
                a, q = rnd.uniform(0, math.tau), rnd.uniform(0.2, 1.0) * r
                x, y, d = u + q * math.cos(a), z + q * math.sin(a), o + rnd.uniform(0.05, 0.2)
                t, s = rnd.uniform(0, math.tau), rnd.uniform(0.06, 0.1)
                pts = [(x + s * 1.5 * math.cos(t + h), d + 0.05 * math.sin(t * 3 + h), y + s * math.sin(t + h)) for h in (0, 1.6, 3.14, 4.7)]
                self.face(pts, P, rnd.choice(("#5d7040", "#48592f", "#74814d", "#8f8557", "#a08a5c")))

    def pane(self, pts, z0, z1, u0, u1, surf="rb_glass"):
        """Glass of any outline: (u, o, z) points, numbered as one window."""
        self.win += 1
        k = float(self.win)
        self.face(pts, surf, "#000000", [(k + 0.02 + 0.96 * (p[0] - u0) / (u1 - u0), (p[2] - z0) / (z1 - z0)) for p in pts])


def head(uc, w, zs, rise, n=6):
    """Points of a flattened round head from right to left."""
    return [(uc + w / 2 * math.cos(math.pi * k / n), zs + rise * math.sin(math.pi * k / n)) for k in range(n + 1)]


def dormer(m, u, f, z0, w, h, back, col=WHITE, lid="#777d80"):
    """A round-topped dormer: front at o = f, its box running back to o = back."""
    zs, rise = z0 + h * 0.72, h * 0.28
    n = 4 if m.far else 6
    m.plate(P, col, [(u - w / 2, z0), (u + w / 2, z0)] + head(u, w, zs, rise, n), back, f)
    a, b = head(u, w + 0.2, zs + 0.02, rise + 0.08, n), head(u, w + 0.02, zs, rise, n)
    for k in range(n):                                        # lead over the top
        m.face([(a[k][0], f + 0.08, a[k][1]), (a[k + 1][0], f + 0.08, a[k + 1][1]), (a[k + 1][0], back, a[k + 1][1]), (a[k][0], back, a[k][1])][::-1], P, lid)
        m.face([(b[k][0], f + 0.08, b[k][1]), (a[k][0], f + 0.08, a[k][1]), (a[k + 1][0], f + 0.08, a[k + 1][1]), (b[k + 1][0], f + 0.08, b[k + 1][1])], P, col)
    g = w - 0.34
    pts = [(u - g / 2, z0 + 0.16), (u + g / 2, z0 + 0.16)] + head(u, g, zs, rise - 0.14, n)
    m.pane([(q[0], f + 0.01, q[1]) for q in pts], z0, z0 + h, u - w / 2, u + w / 2)
    if not m.far:
        mz = z0 + 0.16 + (h - 0.3) * 0.5
        m.box(P, col, u - g / 2, u + g / 2, f, f + 0.05, mz - 0.03, mz + 0.03, "FTD")
        m.fq(P, col, u - 0.02, u + 0.02, z0 + 0.16, z0 + h - 0.13, f + 0.03)


# ------------------------------------------------------------------------------------ B5 B6 B7: one buff brick terrace
YB, YB2 = "#c0ab88", "#aa9672"
TILE2 = "#5d4437"


def terrace_front(m, L, z0, eave, n, shop):
    wins = row(n, 0, L, 11.35, 1.08, 1.95, arch=0.24, frame="#eeebe2", nx=1, nz=1, sill="#e8e3d6")
    m.wall(SK, YB, 0, L, 10.4, eave, wins)
    if not m.far:
        for x in wins:                                          # curved brick head
            hw, d = x["w"] / 2 + 0.03, x["z"] + x["h"]
            q = [(x["u"] - hw * math.cos(math.pi * k / 6), d - 0.24 + 0.24 * math.sin(math.pi * k / 6)) for k in range(7)]
            for p0, p1 in zip(q, q[1:]):
                m.line(YB2, (p0[0], p0[1] + 0.1), (p1[0], p1[1] + 0.1), 0.2, 0.008, "rb_stock")
    m.box(SK, YB2, 0, L, 0, 0.08, 10.98, 11.1, "FTD")
    m.box(SK, YB2, 0, L, 0, 0.09, eave - 0.66, eave - 0.52, "FD")
    m.dentils(YB2, 0, L, 0.3, 0.15, 0.17, 0, 0.14, eave - 0.4, SK)
    m.box(SK, YB, 0, L, -0.3, 0.2, eave - 0.23, eave, "FTDLR")
    m.box(P, "#222325", 0, L, 0.18, 0.34, eave - 0.02, eave + 0.12, "FTD")             # gutter
    m.shop(0, L, z0, 10.95, **shop)


def terrace(m):
    R = 3.4
    # B5: maroon, door on the left, one wide window in three parts with small lights over it
    L = on(m, (-1921.0, -122.4), (-1924.4, -126.3))
    body(m, "B5", SK, YB, 6.6, 14.7, low=(10.4, 1.0))
    terrace_front(m, L, 7.8, 14.95, 2, dict(col="#571b2b", layout=[["d", 1.0], ["w3", 3.4]], text="CURRY HOUSE", tcol="#efe6d4", fascia=0.66, cornice=0.14, transom=0.5, stall=0.6, th=0.32))
    m.roof_u(TI, TILE2, 0, L, -9.0, -0.1, 14.9, R, (SK, YB))
    for u in (L * 0.27, L * 0.73):
        dormer(m, u, -0.75, 15.35, 1.3, 1.85, -3.6)
    m.chimney(0.1, -3.4, 15.5, 19.4, 0.8, 1.7, "#a98d63", 4)
    # B6: lilac-pink, an arched window of three lights between two doors, thin gold lettering
    L = on(m, (-1924.4, -126.3), (-1928.6, -131.0))
    body(m, "B6", SK, YB, 6.0, 15.2, low=(10.3, 1.0))
    terrace_front(m, L, 7.52, 15.3, 2, dict(col="#cdb4c6", layout=[["p", 1.0], ["a", 3.2], ["p", 1.0]], text="NAIL BAR", tcol="#a5803c", fascia=0.72, cornice=0.14, th=0.24, stall=0.75))
    m.roof_u(TI, TILE2, 0, L, -9.0, -0.1, 15.25, R, (SK, YB))
    for u in (L * 0.27, L * 0.73):
        dormer(m, u, -0.75, 15.7, 1.3, 1.85, -3.6)
    m.chimney(0.1, -4.5, 16.0, 19.6, 0.9, 1.6, "#a98d63", 4)
    # B7: cream front with green panels and a grey-green board
    L = on(m, (-1928.6, -131.0), (-1933.1, -136.1))
    body(m, "B7", SK, YB, 6.2, 15.2, low=(10.3, 1.0))
    terrace_front(m, L, 7.48, 15.3, 3, dict(col="#eae5d6", layout=[["w", 2.0], ["d", 1.0], ["w", 2.8]], text="TRATTORIA", tcol="#2d3b33", fcol="#b7bfae", scol="#3f6a4d", fascia=0.66, cornice=0.14, th=0.32, stall=0.62, transom=0.45))
    # its roof ends on the flank wall, which runs back a little askew
    back7 = m.loc((-1944.7, -124.7))
    sk = lambda o: L + (back7[0] - L) * o / back7[1] + 0.14
    oa, ob, om, zr = -9.0, -0.1, -4.55, 15.25 + R
    zf = 15.25 - 0.25 * R / (ob - om)
    m.face([(0, ob + 0.25, zf), (sk(ob), ob + 0.25, zf), (sk(om), om, zr), (0, om, zr)], TI, TILE2)
    m.face([(sk(oa), oa - 0.25, zf), (0, oa - 0.25, zf), (0, om, zr), (sk(om), om, zr)], TI, TILE2)
    m.face([(0, oa, 15.2), (0, ob, 15.2), (0, om, zr)], SK, YB)
    for u in (L * 0.27, L * 0.73):
        dormer(m, u, -0.75, 15.7, 1.3, 1.85, -3.6)
    m.chimney(L - 0.62, -4.55, 16.0, 20.4, 0.85, 1.6, "#a98d63", 3)
    if not m.far:
        for u in (0.05, L * 0.33, L - 0.12):
            m.cyl(P, "#191a1c", u, 0.09, 11.0, 15.2, 0.05, n=5)
    # the flank on Gundolph Square: shopfront round the corner, a blind arch, small sashes, and the gable straight up from it
    F = on(m, (-1933.1, -136.1), (-1944.7, -124.7))
    fl = 0.05
    m.shop(0.02, 3.3, 7.48, 10.95, "#eae5d6", [["w", 3.0]], text=None, o=0.2, fcol="#b7bfae", scol="#3f6a4d", fascia=0.66, cornice=0.14, stall=0.62, transom=0.45)
    small = dict(w=0.7, h=1.25, frame="#eeebe2", nx=1, nz=1, sill="#e8e3d6", rev=0.03)
    big = dict(small, w=0.95, h=1.7)
    m.wall(SK, YB, 0.0, 9.1, 10.95, 15.25, [dict(u=2.3, z=11.4, w=1.1, h=1.95, arch=0.3, kind=None, rev=0.05, sill="#e8e3d6"), dict(u=5.2, z=11.9, **small), dict(u=7.9, z=11.9, **small)], o=fl, thick=0.4)
    m.wall(SK, YB, 3.3, F, 6.2, 10.95, [dict(u=6.2, z=9.0, **small), dict(big, u=10.6, z=8.9)], o=fl)
    m.wall(SK, YB, 9.1, F, 10.95, 15.2, [dict(big, u=11.6, z=11.9), dict(big, u=14.4, z=11.9)], o=fl)
    m.fq(SK, YB2, 1.7, 2.9, 11.35, 13.4, 0.012)
    m.box(SK, YB2, 0, 9.2, 0, 0.13, 10.98, 11.1, "FTD")
    m.box(SK, YB2, 0, 9.2, 0, 0.13, 14.6, 14.74, "FD")
    m.dentils(YB2, 0, 9.2, 0.3, 0.15, 0.17, 0, 0.17, 14.88, SK)
    m.box(SK, YB, 0, 9.2, 0, 0.22, 15.05, 15.27, "FTDLR")
    g0, g1, gm = 0.05, 9.05, 4.55
    m.face([(g0, fl, 15.2), (g1, fl, 15.2), (gm, fl, zr)], SK, YB)
    m.fq(SK, YB2, gm - 0.7, gm + 0.7, 15.75, 17.1, fl + 0.006)                      # sunk panel in the gable
    if not m.far:
        for a, b in (((gm - 0.75, 15.75), (gm - 0.75, 17.1)), ((gm - 0.8, 17.12), (gm + 0.8, 17.12)), ((gm + 0.75, 15.75), (gm + 0.75, 17.1))):
            m.line("#8d7b58", a, b, 0.09, fl + 0.012, SK)
        m.cyl(P, "#191a1c", 0.35, 0.17, 11.0, 15.2, 0.05, n=5)
    for a, b in (((g0 - 0.25, 15.08), (gm, zr + 0.02)), ((gm, zr + 0.02), (g1 + 0.25, 15.08))):      # verge
        m.bar(P, "#3b332d", a, b, 0.17, -0.1, fl + 0.12)
    # the square bay at the left end: white below, flat-topped buff brick with a sunk panel above
    L = on(m, (-1918.4, -124.3), (-1921.0, -122.4))
    m.wall(PL, "#efede6", 0, L, 7.0, 10.75, [], o=0.02)
    m.wall(SK, YB, 0.35, L, 10.75, 15.55, [dict(u=1.85, z=11.35, w=1.2, h=2.75, arch=0.4, kind=None, rev=0.16, sill=None)], o=0.1)
    m.fq(SK, YB2, 1.2, 2.5, 11.3, 14.15, -0.05)
    m.box(PL, "#efede6", 0.25, L, 0, 0.24, 10.6, 10.88, "FLRTD")
    m.box(SK, YB2, 0.3, L + 0.05, -0.3, 0.26, 15.3, 15.6, "FLRTD")
    m.box(SK, YB, 0.35, 0.45, -5.0, 0.1, 10.75, 15.5, "L")
    m.box(P, BLACK, 0, L, 0, 0.06, 7.0, 8.0, "FT")
    m.box(P, "#571a26", 1.5, 2.2, -0.05, 0.04, 11.6, 13.7, "FLRTD")
    m.box(P, "#571a26", 1.2, 2.25, 0.02, 0.1, 8.7, 10.25, "FLRTD")
    for k, c in enumerate("CURRY"):
        m.text(c, 1.85, 13.35 - k * 0.38, 0.24, 0.05, "#efe6d4")


# ------------------------------------------------------------------------------------ B40 B39 B38: three gabled houses
def gables2(m):
    white = "#f1efe9"
    # --- B40: smooth white gable, two windows of three lights, black shopfront
    L = on(m, (-1915.8, -120.4), (-1918.4, -124.3))
    body(m, "B40", PL, "#e6e2d8", 6.8, 12.6, inset=0.6, low=(10.3, 1.3))
    o, J, E, A = 0.12, 10.5, 13.0, 16.0
    lo = dict(u=2.35, z=11.0, w=2.05, h=1.45, kind="lead", nx=2, frame=OAK, sill=OAK, rev=0.05)
    m.wall(PL, white, 0, L, J, E, [lo], o=o, thick=0.9)
    if m.far:
        gable_front(m, white, L, J, E, A, o)
        m.glass(1.55, 3.15, 13.15, 14.1, o + 0.03)
    else:
        a, b, c, d = 1.55, 3.15, 13.15, 14.1
        k = (A - E) / (L / 2)
        m.face([(0, o, E), (L, o, E), (L - (c - E) / k, o, c), ((c - E) / k, o, c)], PL, white)
        m.face([((c - E) / k, o, c), (a, o, c), (a, o, d), ((d - E) / k, o, d)], PL, white)
        m.face([(b, o, c), (L - (c - E) / k, o, c), (L - (d - E) / k, o, d), (b, o, d)], PL, white)
        m.face([((d - E) / k, o, d), (L - (d - E) / k, o, d), (L / 2, o, A)], PL, white)
        m.sash(dict(kind="lead", nx=2, frame=OAK), a, b, c, d, o - 0.04)
        m.box(P, OAK, a - 0.06, b + 0.06, o, o + 0.08, d, d + 0.08, "FLRTD")
        m.box(P, OAK, 1.2, 3.5, o, o + 0.16, 12.45, 12.57, "FLRTD")
        # lamp bracket on the right
        m.box(P, "#1b1c1e", 4.35, 4.39, o, o + 1.2, 11.35, 11.39, "FLRTD")
        m.box(P, "#1b1c1e", 4.35, 4.39, o, o + 0.03, 11.0, 11.8, "FLR")
    barge(m, L, E, A, o, t=0.3)
    m.roof_o(TI, "#5f3f31", 0, L, -8.5, o + 0.1, E, A - E, back=(PL, white))
    m.box(P, BLACK, 0, L, -0.6, o, J - 0.12, J, "FLRD")
    m.shop(0, L, 7.88, J - 0.1, "#1b1a1c", [["w", 2.4], ["d", 1.0], ["w", 1.0]], fascia=0.38, o=-0.4, text="TEA ROOM", tcol="#e6dcc2", th=0.17, cornice=0.08, stall=0.4, transom=0.0)
    m.box(P, OAK, L - 0.22, L, -0.45, o - 0.1, 7.0, J, "FLR")
    if not m.far:
        m.leaves([(u, 10.3 - 0.13 * k, 0.24) for u in (0.4, 3.2) for k in range(6)], -0.05, 7, 3)      # foliage hung about the door
    # --- B39: tall timbered gable over a varnished orange-brown shopfront with a green board
    L = on(m, (-1913.6, -116.8), (-1915.8, -120.4))
    body(m, "B39", PL, "#d9d4c8", 6.9, 12.8, inset=0.6, low=(10.5, 1.3))
    o, J, E, A = 0.18, 10.72, 13.05, 16.4
    W2 = dict(kind="lead", frame=OAK, sill=None, rev=0.03, ft=0.05)
    m.wall(PL, white, 0, L, J, E, [dict(u=2.1, z=11.5, w=1.95, h=0.66, nx=3, **W2), dict(u=2.1, z=12.24, w=1.95, h=0.74, nx=3, **W2),
                                   dict(u=0.6, z=12.24, w=0.88, h=0.74, nx=1, **W2), dict(u=3.6, z=12.24, w=0.88, h=0.74, nx=1, **W2)], o=o, thick=0.9)
    studs(m, [0.08, 1.09, 3.11, L - 0.08], J, E, o, 0.14)
    studs(m, [0.6, 1.6, 2.1, 2.6, 3.6], J, 11.4, o, 0.15)
    for z in (J + 0.08, 11.43, 12.19, E - 0.04):
        rail(m, 0, L, z, o, 0.13)
    gable_front(m, white, L, J, E, A, o)
    k = (A - E) / (L / 2)
    studs(m, [L / 2], E, A - 0.3, o, 0.16)
    rail(m, (14.75 - E) / k, L - (14.75 - E) / k, 14.75, o, 0.15)
    for sg in (-1, 1):                                        # curved braces crossing the gable
        q = [(L / 2 + sg * 0.12, 14.85), (L / 2 + sg * 0.66, 14.45), (L / 2 + sg * 1.1, 13.85), (L / 2 + sg * 1.4, E)]
        for p0, p1 in zip(q, q[1:]):
            m.bar(P, OAK, p0, p1, 0.15, o - 0.02, o + 0.05)
        m.bar(P, OAK, (L / 2 + sg * 0.72, E), (L / 2 + sg * 0.42, 14.7), 0.1, o - 0.02, o + 0.04)
        m.bar(P, OAK, (L / 2, A - 0.75), (L / 2 + sg * 0.6, 14.75), 0.12, o - 0.02, o + 0.045)
    barge(m, L, E, A, o)
    m.roof_o(TI, "#5f3f31", 0, L, -9.0, o + 0.1, E, A - E, back=(PL, white))
    jetty(m, L, J, -0.6, o)
    m.shop(0, L, 8.0, J - 0.14, "#a8672f", [["w", 2.3], ["d", 1.0], ["p", 0.5]], fascia=0.42, o=-0.45, text="LUNCHES", tcol="#e2bd58", th=0.24, cornice=0.09, stall=0.6, transom=0.5, fcol="#2f4f38")
    m.chimney(L + 0.1, -5.5, 14.0, 17.9, 1.3, 0.8, "#7a4636", 3)
    # --- B38: lower timbered gable with one long band of leaded lights
    L = on(m, (-1911.3, -113.2), (-1913.6, -116.8))
    body(m, "B38", PL, "#d9d4c8", 6.9, 12.8, inset=0.6, low=(10.5, 1.3))
    o, J, E, A = 0.1, 10.8, 13.05, 16.0
    m.wall(PL, white, 0, L, J, E, [dict(u=L / 2, z=12.2, w=L - 0.3, h=0.8, nx=7, **W2)], o=o, thick=0.9)
    studs(m, [0.1 + (L - 0.2) * k / 9 for k in range(10)], J, 12.12, o, 0.14)
    studs(m, [0.1 + (L - 0.2) * k / 4 for k in range(5)], 12.12, E, o, 0.13)
    for z in (J + 0.1, 12.12, E - 0.02):
        rail(m, 0, L, z, o, 0.15)
    gable_front(m, white, L, J, E, A, o)
    k = (A - E) / (L / 2)
    studs(m, [L / 2], E, A - 0.3, o, 0.15)
    rail(m, (14.6 - E) / k, L - (14.6 - E) / k, 14.6, o, 0.14)
    for sg in (-1, 1):
        q = [(L / 2 + sg * 0.1, 14.6), (L / 2 + sg * 0.75, 14.15), (L / 2 + sg * 1.45, E)]
        for p0, p1 in zip(q, q[1:]):
            m.bar(P, OAK, p0, p1, 0.14, o - 0.02, o + 0.05)
        m.bar(P, OAK, (L / 2 + sg * 0.62, E), (L / 2 + sg * 0.48, 14.3), 0.1, o - 0.02, o + 0.04)
        m.bar(P, OAK, (L / 2, A - 0.7), (L / 2 + sg * 0.55, 14.6), 0.1, o - 0.02, o + 0.04)
    barge(m, L, E, A, o)
    m.roof_o(TI, "#5f3f31", 0, L, -9.0, o + 0.1, E, A - E, back=(PL, white))
    jetty(m, L, J, -0.6, o)
    m.shop(0, L, 8.06, J - 0.14, "#201d1c", [["w", 2.7], ["d", 1.0]], fascia=0.42, o=-0.45, text="COFFEE", tcol="#d8cfae", th=0.22, cornice=0.1, stall=0.55, transom=0.5)
    m.box(P, OAK, 0, 0.2, -0.45, o - 0.05, 7.4, J, "FLR")
    m.hang(L * 0.45, 11.7, 0.5, 1.0, BLACK, "C", "#d8d5cc", arm=0.8, th=0.4)


# ------------------------------------------------------------------------------------ B36: Royal Victoria and Bull Hotel
# local frame of the front: 24.13 m, left end next to B35; the carriage way is the middle three of the nine bays
S9 = 18.58
PA, PB, PB2, DEEP = 6.54, 12.04, 10.3, 4.5


def bull2(m):
    L = on(m, (-1898.1, -93.0), (-1911.3, -113.2))
    brick, headb, cream = "#8e7455", "#7b6345", "#fff6e2"
    S, G, T, E, TE = S9, 8.25, 12.2, 18.3, 19.55
    pa, pb = PA, PB
    PZ = 11.5
    F = [m.loc(p) for p in FOOT["B36"]]
    # rear outline, from the left-hand party wall round to the right-hand one
    lf, lb, n0, n1, n2, r0, r1, r2, r3, r4 = F[6], F[7], F[8], F[9], F[10], F[11], F[12], F[13], F[14], F[15]
    yl = n0[1] + (pa - n0[0]) * (n2[1] - n0[1]) / (n2[0] - n0[0])
    yr = n0[1] + (PB2 - n0[0]) * (n2[1] - n0[1]) / (n2[0] - n0[0])
    left = [(0, -0.3), (pa, -0.3), (pa, yl), n0, lb, lf]
    right = [(pb, -0.3), (L, -0.3), r4, r3, r2, r1, r0, n2, (PB2, yr), (PB2, -DEEP), (pb, -DEEP)]
    whole = [(0, -0.3), (L, -0.3), r4, r3, r2, r1, r0, n2, n0, lb, lf]
    for ring in (left, right):
        m.prism(BR, brick, ring, 7.0, PZ, None)
    m.prism(BR, brick, whole, PZ, 16.9, ROOF)
    back_windows(m, "B36", 12.2, 16.9)
    # the way through: boarded ceiling, cream walls, doors folded back, a round post, raised pavements
    m.box(PL, "#d8cdb4", pa, pb, -20.0, 0.0, PZ - 0.02, PZ, "D")
    m.box(PL, "#e9dfc6", pa, pa + 0.03, yl - 0.02, 0, 7.2, PZ, "R")
    m.box(PL, "#e9dfc6", pb - 0.03, pb, -DEEP, 0, 7.2, PZ, "L")
    m.box(PL, "#e9dfc6", PB2 - 0.03, PB2, yr - 0.02, -DEEP, 7.2, PZ, "L")
    m.fq(PL, "#e9dfc6", PB2, pb, 7.2, PZ, -DEEP + 0.02)
    if not m.far:
        for u, f in ((pa + 0.03, "R"), (pb - 0.03, "L")):
            s = 1 if f == "R" else -1
            m.box(P, BLACK, min(u, u + s * 0.05), max(u, u + s * 0.05), -3.4, -0.5, 8.2, 10.95, f + "FK")
            m.box(P, "#f0e6cc", min(u, u + s * 0.08), max(u, u + s * 0.08), -3.2, -0.7, 8.4, 10.75, f + "FK")
            for k in range(1, 8):
                o = -3.2 + 2.5 * k / 8
                m.box(P, "#cdbf9f", min(u + s * 0.08, u + s * 0.085), max(u + s * 0.08, u + s * 0.085), o - 0.012, o + 0.012, 8.4, 10.75, f)
        for o, a, b in ((-6.4, 8.25, 10.6), (-9.2, 9.3, 10.7), (-11.4, 9.3, 10.7)):          # room door and dark windows on the right
            m.box(P, "#8a5a33" if o == -6.4 else "#2b2e30", PB2 - 0.08, PB2 - 0.03, o - 0.75, o + 0.75, a, b, "LFKT")
        m.box(P, "#8a5a33", PB2 + 0.3, PB2 + 1.35, -DEEP, -DEEP + 0.08, 8.25, 10.5, "FLRT")
        m.box(P, "#26282b", PB2 + 0.35, PB2 + 1.3, -DEEP, -DEEP + 0.3, 10.75, 11.3, "FLRTD")
        m.cyl(PL, "#e9dfc6", pa + 1.45, -5.4, 8.0, PZ, 0.17, n=8)
        for k in range(1, 6):
            m.box(PL, "#c4b89c", pa, pb, -3.0 * k - 0.05, -3.0 * k + 0.05, PZ - 0.14, PZ, "FKD")
    # --- the main range: cream-painted ground floor, yellow-brown brick over it, nine bays
    n = 9
    us = [S * (k + 0.5) / n for k in range(n)]
    gw = [dict(u=u, z=9.25, w=1.18, h=2.25, frame="#ece2c4", reveal=(PL, cream), sill=BLACK, nx=3, nz=3) for k, u in enumerate(us) if k < 3 or k > 5]
    m.wall(PL, cream, 0, pa, G - 1.2, T, [x for x in gw if x["u"] < pa])
    m.wall(PL, cream, pb, S, G - 1.2, T, [x for x in gw if x["u"] > pb])
    m.wall(PL, cream, pa, pb, PZ, T, [], ends=False)
    m.box(P, BLACK, 0, pa, 0, 0.05, G - 1.2, G + 0.55, "FT")
    m.box(P, BLACK, pb, S, 0, 0.05, G - 1.2, G + 0.55, "FT")
    m.box(P, "#26262a", 0, S, 0, 0.1, T, T + 0.12, "FTD")
    ws = dict(frame=WHITE, reveal=(P, "#e9e6dc"), sill="#d9d4c6")
    m.wall(BR, brick, 0, S, T, E, [dict(u=u, z=12.62, w=1.3, h=2.3, nx=2, nz=2, **ws) for u in us] + [dict(u=u, z=16.55, w=1.2, h=1.3, nx=2, nz=1, **ws) for u in us], lintel=(BR, headb))
    m.box(P, "#e2d6b9", 0, S, 0, 0.18, E - 0.3, E, "FD")
    m.dentils("#d6c9a9", 0, S, 0.5, 0.2, 0.18, 0, 0.42, E, P)
    m.box(P, "#ece1c6", -0.05, S + 0.02, -0.4, 0.5, E + 0.18, E + 0.42, "FTDL")
    m.box(P, "#1d1e21", -0.05, S + 0.02, 0.4, 0.62, E + 0.42, E + 0.56, "FTD")
    m.box(BR, brick, 0, S, -10.0, -0.3, 16.5, E + 0.3, "LK")
    m.roof_u(SL, "#54504d", -0.05, S, -10.0, 0.4, E + 0.4, 2.3, (BR, brick), over=0.1)
    # the name in thick red letters standing well off the wall, just over the first-floor windows
    m.bold = 0.025
    if not m.far:
        m.text("ROYAL VICTORIA & BULL HOTEL", S * 0.5, 15.83, 0.6, 0.07, "#c8323a", S * 0.8, extrude=0.07)
    else:
        m.fq(P, "#a9504a", S * 0.1, S * 0.9, 15.72, 15.95, 0.05)
    m.bold = 0.0
    pitch(m, [(-1907.8, -83.7), (-1922.3, -69.8), (-1927.5, -75.9), (-1914.5, -89.6)], 16.9, 2.4)
    pitch(m, [(-1920.8, -92.3), (-1933.8, -82.2), (-1938.4, -87.3), (-1925.4, -97.7)], 16.9, 2.2)
    # --- black and white fluted beam nearly flush over the way in, white posts on black feet
    c = (pa + pb) / 2
    for u in (pa + 0.2, pb - 0.2):
        m.box(PL, "#f4ecda", u - 0.24, u + 0.24, -0.25, 0.3, 7.2, PZ, "FLRK")
        m.box(P, BLACK, u - 0.34, u + 0.34, -0.3, 0.42, 7.2, 8.85, "FLRTK")
        m.box(P, BLACK, u - 0.32, u + 0.32, -0.25, 0.4, PZ - 0.36, PZ - 0.1, "FLRTD")
    m.box(P, "#efe8d8", pa - 0.35, pb + 0.35, -0.2, 0.34, PZ - 0.1, PZ + 0.62, "FLRD")
    m.box(P, "#1e1f22", pa - 0.45, pb + 0.45, 0, 0.5, PZ + 0.62, PZ + 0.74, "FLRTD")
    if not m.far:
        w = pb - pa + 0.7
        for k in range(15):
            u = pa - 0.35 + w * (k + 0.5) / 15
            m.fq(P, "#1e1f22", u - 0.07, u + 0.07, PZ + 0.3, PZ + 0.6, 0.35)
        m.fq(P, "#1e1f22", pa - 0.35, pb + 0.35, PZ + 0.52, PZ + 0.62, 0.352)
        # royal arms on a stone bracket: quartered shield in a garter, crown, gilt lion and white unicorn
        z = PZ + 0.95
        m.box(P, "#dccfae", c - 1.15, c + 1.15, 0.1, 0.55, z, z + 0.2, "FLRTD")
        m.box(P, "#c9ba95", c - 0.95, c + 0.95, 0.1, 0.42, z - 0.16, z, "FLRD")
        z += 0.2
        disc = [(c + 0.42 * math.cos(math.tau * k / 14), z + 0.62 + 0.52 * math.sin(math.tau * k / 14)) for k in range(14)]
        m.plate(P, "#4d6a86", disc, 0.15, 0.4)
        sh = [(c - 0.27, z + 0.42), (c, z + 0.22), (c + 0.27, z + 0.42), (c + 0.27, z + 0.92), (c - 0.27, z + 0.92)]
        m.plate(P, "#b04038", sh, 0.35, 0.46)
        m.face([(c, 0.465, z + 0.6), (c + 0.27, 0.465, z + 0.6), (c + 0.27, 0.465, z + 0.92), (c, 0.465, z + 0.92)], P, "#c9a240")
        m.face([(c, 0.465, z + 0.22), (c, 0.465, z + 0.6), (c - 0.27, 0.465, z + 0.6), (c - 0.27, 0.465, z + 0.42)], P, "#3a5c93")
        m.plate(P, "#7c4b33", [(c - 0.2, z + 1.14), (c + 0.2, z + 1.14), (c + 0.27, z + 1.34), (c + 0.1, z + 1.46), (c - 0.1, z + 1.46), (c - 0.27, z + 1.34)], 0.2, 0.42)
        for sg, col in ((-1, "#b78a45"), (1, "#e3ddcf")):
            pts = [(0.44, 0.0), (0.72, 0.0), (0.76, 0.3), (0.92, 0.0), (1.08, 0.04), (0.98, 0.45), (0.86, 0.75), (0.82, 1.0), (0.68, 1.12), (0.5, 1.06), (0.46, 0.9), (0.54, 0.8), (0.42, 0.62), (0.52, 0.45)]
            pp = [(c + sg * a, z + b) for a, b in pts]
            m.plate(P, col, pp if sg > 0 else pp[::-1], 0.15, 0.42)
        # hanging sign with a crown, plaque, floodlights
        u = pb + 0.75
        m.hang(u, 14.3, 1.05, 1.35, "#f2f0ea", None, arm=1.6, edge="#26262a")
        for sg in (-1, 1):
            q = [(-0.3, 0.05), (0.3, 0.05), (0.36, 0.42), (0.18, 0.26), (0, 0.5), (-0.18, 0.26), (-0.36, 0.42)]
            q = [(u + sg * 0.036, 0.98 + a, 14.4 + b - 0.05) for a, b in q]
            m.face(q if sg < 0 else q[::-1], P, "#c6963a")
            m.text("THE BULL", u + sg * 0.036, 13.95, 0.15, 0.98, "#a8323a", 0.85, side="L" if sg < 0 else "R")
        m.box(P, "#4a2f27", pa - 0.67, pa - 0.38, 0, 0.05, 10.2, 10.75, "FLRTD")      # small plaque between the last window and the way in
        for u in (3.2, 15.4):
            m.box(P, "#1b1c1f", u - 0.35, u + 0.35, 0.3, 0.75, T + 0.22, T + 0.32, "FLRTDK")
            m.box(P, "#1b1c1f", u - 0.03, u + 0.03, 0, 0.4, T + 0.12, T + 0.22, "FLRTD")
    # --- the taller entrance part: cream arch under two rows of three sashes
    W = L - S
    c = S + W / 2
    br2 = "#7d6848"
    m.wall(BR, br2, S, L, 12.4, TE, row(3, S + 0.25, L - 0.2, 13.45, 1.0, 1.95, nx=2, nz=2, **ws) + row(3, S + 0.25, L - 0.2, 16.85, 1.0, 1.25, nx=2, nz=1, **ws), o=0.05, lintel=(BR, "#8a5a40"))
    m.box(BR, "#66543a", S - 0.03, L + 0.03, -0.35, 0.12, TE, TE + 0.16, "FLRTD")
    m.box(P, "#8d8778", S - 0.03, L + 0.03, -0.35, 0.16, TE + 0.16, TE + 0.24, "FLRTD")
    m.box(BR, br2, S, L - 0.02, -9.5, -0.3, 16.5, TE, "LK")
    m.box(PL, "#bfa271", S, L - 0.01, -9.5, -1.3, 13.0, TE, "R")
    m.box(BR, br2, S, L, -1.3, -0.3, 12.4, TE, "R")
    m.roof_u(SL, "#54504d", S - 0.1, L + 0.1, -9.5, -0.2, TE, 1.9, None, over=0.05, hip=2.0)
    m.chimney(L - 0.6, -4.2, 17.0, 21.6, 1.0, 1.7, "#7a4636", 0)
    m.chimney(S - 6.0, -5.0, 19.5, 22.3, 1.5, 0.8, "#6d4433", 4)
    m.chimney(0.6, -5.0, 19.0, 21.9, 1.0, 0.8, "#6d4433", 3)
    o, sp, ax, ay, top = 0.28, 10.35, 2.05, 1.7, 12.45
    N = 4 if m.far else 14
    arc = [(c + ax * math.cos(math.pi * k / N), sp + ay * math.sin(math.pi * k / N)) for k in range(N + 1)]
    for sg in (-1, 1):
        e = S if sg < 0 else L
        a = c + sg * ax
        m.fq(PL, cream, min(e, a), max(e, a), G - 0.9, sp, o)
        half = sorted([q for q in arc if (q[0] - c) * sg >= -1e-6], key=lambda q: q[1])
        pts = half + [(c, top), (e, top), (e, sp)]
        m.face([(q[0], o, q[1]) for q in (pts if sg < 0 else pts[::-1])], PL, cream)
        m.box(P, "#24302e", min(e, a) - 0.02, max(e, a) + 0.02, 0, o + 0.05, 7.2, 9.45, "FLRT")
        m.box(PL, cream, min(e, a), max(e, a), -0.3, o, G - 0.9, top, "LR")
    m.box(PL, "#f2ead6", S - 0.12, L + 0.06, 0, o + 0.12, top - 0.02, top + 0.12, "FLRTD")
    m.dentils("#e4d9bf", S, L, 0.2, 0.1, 0.1, 0, o + 0.18, top + 0.12)
    m.box(PL, "#f2ead6", S - 0.18, L + 0.1, 0, o + 0.34, top + 0.22, top + 0.42, "FLRTD")
    m.face([(q[0], 0.02, q[1]) for q in arc], P, "#241b18")
    if not m.far:
        for q, r in zip(arc, arc[1:]):
            m.face([(r[0], o, r[1]), (q[0], o, q[1]), (q[0], 0.0, q[1]), (r[0], 0.0, r[1])][::-1], PL, cream)
        for f, col in ((1.045, "#fbf5e6"), (1.12, "#cfc3a6")):
            big = [(c + (q[0] - c) * f, sp + (q[1] - sp) * f) for q in arc]
            for q, r in zip(big, big[1:]):
                m.line(col, r, q, 0.05, o + 0.012)
        ring = [(c + 1.0 * math.cos(2 * math.pi * k / 20), 11.15 + 0.68 * math.sin(2 * math.pi * k / 20)) for k in range(21)]
        for q, r in zip(ring, ring[1:]):
            m.line("#b08d45", q, r, 0.02, 0.03)
        m.text("COCKTAILS", c, 11.1, 0.26, 0.05, "#d9b765", 1.8)
        m.bold = 0.02
        for word, a0, a1 in (("BULL", 152, 116), ("HOTEL", 66, 26)):            # raised letters, with the shadow they need to be read
            for k, ch in enumerate(word):
                t = math.radians(a0 + (a1 - a0) * (k + 0.5) / len(word))
                x, z = c + 2.36 * math.cos(t), sp + 1.98 * math.sin(t)
                m.text(ch, x + 0.025, z - 0.025, 0.32, o + 0.02, "#8f7f5e", turn=t - math.pi / 2)
                m.text(ch, x, z, 0.32, o + 0.05, "#c8b791", turn=t - math.pi / 2)
        m.bold = 0.0
        for sg in (-1, 1):                                                      # hanging swags, thick in the middle
            q = [(c + sg * (0.36 + 0.95 * k / 6), 12.4 - 0.2 * math.sin(math.pi * k / 6)) for k in range(7)]
            r = [0.035 + 0.05 * math.sin(math.pi * k / 6) for k in range(7)]
            for k in range(6):
                m.tube(PL, "#e9dfc6", (q[k][0], o + 0.03, q[k][1]), (q[k + 1][0], o + 0.03, q[k + 1][1]), r[k], r[k + 1], 6)
        hz = 12.42                                                              # bull's head
        m.tube(P, "#131315", (c, o + 0.05, hz + 0.05), (c, o + 0.38, hz + 0.02), 0.24, 0.22, 8, True)
        m.tube(P, "#131315", (c, o + 0.34, hz + 0.05), (c, o + 0.62, hz - 0.36), 0.21, 0.12, 8, True)
        m.box(P, "#1c1c1f", c - 0.13, c + 0.13, o + 0.52, o + 0.7, hz - 0.46, hz - 0.28)
        for sg in (-1, 1):
            m.tube(P, "#131315", (c + sg * 0.18, o + 0.3, hz + 0.1), (c + sg * 0.42, o + 0.3, hz + 0.03), 0.07, 0.03, 6)
            m.tube(P, "#cfc8b4", (c + sg * 0.14, o + 0.34, hz + 0.18), (c + sg * 0.34, o + 0.42, hz + 0.24), 0.045, 0.035, 6)
            m.tube(P, "#cfc8b4", (c + sg * 0.34, o + 0.42, hz + 0.24), (c + sg * 0.36, o + 0.5, hz + 0.42), 0.035, 0.0, 6)
    m.box(PL, "#f2ead6", S - 0.05, L + 0.02, 0, o + 0.12, sp - 0.14, sp + 0.04, "FLRTD")
    a, b = c - ax, c + ax
    m.fq(P, "#16181a", a, b, 7.2, 9.0, 0.0)
    m.glass(a, b, 9.0, sp - 0.14, 0.0, True, "rb_shop")
    m.box(P, "#8f8c84", a, b, 0, o + 0.05, 7.2, 8.22, "FT")
    if not m.far:
        for u in (a + 0.05, a + 0.7, c - 0.62, c + 0.62, b - 0.7, b - 0.05):
            m.box(P, "#f2ead6", u - 0.05, u + 0.05, 0, 0.09, 9.0, sp - 0.14, "FLR")
        m.box(P, "#f2ead6", a, b, 0, 0.08, 8.95, 9.05, "FTD")
        m.box(P, "#121214", c - 0.55, c + 0.55, 0.0, 0.05, 8.24, 10.1, "FLRT")
        for r in range(4):
            for q in range(3):
                m.glass(c - 0.42 + q * 0.29, c - 0.16 + q * 0.29, 8.75 + r * 0.32, 9.02 + r * 0.32, 0.055, r + q == 0, "rb_shop")
        for sg in (-1, 1):                                                      # carved brackets, balls on small pedestals
            u = c + sg * (ax + 0.36)
            m.box(PL, "#efe6cf", u - 0.26, u + 0.26, o, o + 0.16, 9.75, 10.2, "FLRTD")
            m.box(PL, "#efe6cf", u - 0.2, u + 0.2, o, o + 0.1, 9.5, 9.75, "FLRD")
            m.box(PL, "#efe6cf", u - 0.2, u + 0.2, o, o + 0.12, 11.55, 12.1, "FLRTD")
            u = S + 0.12 if sg < 0 else L - 0.25
            m.box(PL, "#efe6cf", u - 0.2, u + 0.2, 0.1, o + 0.24, top + 0.42, top + 0.6, "FLRTDK")
            m.cyl(PL, "#efe6cf", u, 0.32, top + 0.6, top + 0.74, 0.14, 0.08, 10)
            for k in range(7):
                t0, t1 = -math.pi / 2 + math.pi * k / 7, -math.pi / 2 + math.pi * (k + 1) / 7
                m.cyl(PL, "#efe6cf", u, 0.32, top + 0.99 + 0.27 * math.sin(t0), top + 0.99 + 0.27 * math.sin(t1), max(0.27 * math.cos(t0), 0.0), max(0.27 * math.cos(t1), 0.0), 12)
        m.cyl(P, "#1a1b1e", S - 0.12, 0.12, T + 0.1, E + 0.3, 0.06, n=6)
        m.cyl(P, "#1a1b1e", 0.12, 0.12, T + 0.1, E + 0.3, 0.06, n=6)


# ------------------------------------------------------------------------------------ B35: the bar with the bow window
def bar35(m):
    L = on(m, (-1894.4, -87.6), (-1898.1, -93.0))
    col, cream = "#905642", "#eee4cd"
    body(m, "B35", BR, col, 7.2, 14.0, inset=1.5, clip=None)
    ws = dict(frame=WHITE, reveal=(P, "#e9e6dc"), sill="#e4ddcc")
    m.wall(BR, col, 0, L, 11.9, 19.6, row(2, 0.4, L - 0.4, 12.75, 1.4, 1.95, nx=3, nz=2, **ws) + row(2, 0.4, L - 0.4, 15.6, 1.3, 1.5, nx=3, nz=2, **ws) + row(2, 0.4, L - 0.4, 17.9, 1.2, 0.95, nx=3, nz=1, **ws),
           lintel=(BR, "#a05a42"))
    m.box(BR, col, 0, L, -8.0, -0.3, 11.9, 19.6, "LRK")
    m.box(P, "#4a4b4f", 0, L, -8.0, 0, 19.55, 19.6, "T")
    m.box(BR, "#6b3a2d", 0, L, -0.3, 0.1, 19.25, 19.45, "FTDLR")
    m.box(PL, "#ece2cb", 0, L, -1.5, -0.12, 11.12, 11.2, "D")
    m.fq(PL, cream, 0, L, 7.3, 11.2, -1.45)
    m.box(P, "#17181a", 0, L, -0.2, 0.16, 11.1, 11.75, "FLRD")
    m.box(P, BLACK, -0.04, L + 0.04, -0.2, 0.3, 11.75, 11.88, "FLRTD")
    for a in (0, L - 0.35):
        m.box(P, BLACK, a, a + 0.35, -1.45, 0.05, 7.3, 11.12, "FLR")
        m.fq(P, GOLD, a + 0.05, a + 0.09, 8.7, 10.9, 0.056)
        m.fq(P, GOLD, a + 0.26, a + 0.3, 8.7, 10.9, 0.056)
    m.box(PL, cream, 0.35, 0.38, -1.45, -0.05, 9.0, 11.12, "R")
    m.box(PL, cream, L - 0.38, L - 0.35, -1.45, -0.05, 9.0, 11.12, "L")
    # wide bow of small panes, cream frame, black boarded foot
    u0, u1, dep, zb0, zb1 = 1.45, 5.05, 0.5, 9.2, 10.85
    NB = 4 if m.far else 10
    pts = [(u0 + (u1 - u0) * k / NB, -1.42 + dep * (1 - (2.0 * k / NB - 1) ** 2)) for k in range(NB + 1)]
    m.win += 1
    w = float(m.win)
    for k in range(NB):
        a, b = pts[k], pts[k + 1]
        m.face([(a[0], a[1], 7.3), (b[0], b[1], 7.3), (b[0], b[1], zb0 - 0.08), (a[0], a[1], zb0 - 0.08)], P, "#1c1c1e")
        x0, x1 = 0.02 + 0.96 * k / NB, 0.02 + 0.96 * (k + 1) / NB
        m.face([(a[0], a[1], zb0), (b[0], b[1], zb0), (b[0], b[1], zb1), (a[0], a[1], zb1)], "rb_shop", "#000000", [(w + x0, 0), (w + x1, 0), (w + x1, 1), (w + x0, 1)])
        for z, t, e in ((zb0 - 0.04, 0.05, 0.07), (zb1 + 0.05, 0.07, 0.07)) + (() if m.far else tuple((zb0 + (zb1 - zb0) * j / 4, 0.014, 0.012) for j in (1, 2, 3))):
            m.face([(a[0], a[1] + e, z - t), (b[0], b[1] + e, z - t), (b[0], b[1] + e, z + t), (a[0], a[1] + e, z + t)], P, cream)
            if t > 0.03:
                m.face([(a[0], a[1] + e, z + t), (b[0], b[1] + e, z + t), (b[0], b[1] - 0.1, z + t), (a[0], a[1] - 0.1, z + t)], P, cream)
        m.face([(a[0], a[1], zb1 + 0.1), (b[0], b[1], zb1 + 0.1), (b[0], b[1], 11.15), (a[0], a[1], 11.15)], PL, cream)
        if not m.far and k:
            m.fq(P, cream, a[0] - 0.014, a[0] + 0.014, zb0, zb1, a[1] + 0.014)
    for a, b in ((0.5, 1.35), (5.15, 6.0)):                                    # black doors, glazed in the upper half
        m.box(P, "#121315", a, b, -1.45, -1.38, 7.6, 10.55, "FLRT")
        m.box(P, cream, a - 0.05, b + 0.05, -1.45, -1.34, 10.5, 10.6, "FLRTD")
        if m.far:
            continue
        for q in range(2):
            for r in range(3):
                x = a + 0.12 + q * 0.33
                m.glass(x, x + 0.28, 9.35 + r * 0.38, 9.69 + r * 0.38, -1.37, q + r == 0, "rb_shop")
        m.glass(a + 0.05, b - 0.05, 10.65, 11.0, -1.43, True, "rb_shop")
    m.box(BD, "#8d7f6c", 0.35, L - 0.35, -1.45, 0.0, 7.3, 8.36, "FT")           # timber deck
    if not m.far:
        for k in range(8):                                                     # its boards
            m.box(P, "#4d4438", 0.35, L - 0.35, -1.42 + k * 0.18, -1.41 + k * 0.18, 8.355, 8.362, "T")
        for k in range(3):                                                     # brick steps up to the right-hand door
            m.box(BR, "#a3664c", 4.75, L - 0.36, -1.45, -0.35 - k * 0.32, 8.36 + k * 0.13, 8.49 + k * 0.13, "FLT")
        z = 14.15                                                              # lantern on a bracket between the first-floor windows
        m.box(P, "#1a1b1d", L / 2 - 0.02, L / 2 + 0.02, 0, 0.85, z + 0.62, z + 0.66, "FLRTD")
        m.tube(P, "#1a1b1d", (L / 2, 0.02, z + 0.1), (L / 2, 0.55, z + 0.62), 0.02, n=4)
        m.tube(P, "#1a1b1d", (L / 2, 0.75, z - 0.02), (L / 2, 0.75, z + 0.06), 0.05, 0.1, 4, True)
        m.tube(P, "#d9d2b4", (L / 2, 0.75, z + 0.06), (L / 2, 0.75, z + 0.42), 0.1, 0.18, 4)
        m.tube(P, "#1a1b1d", (L / 2, 0.75, z + 0.42), (L / 2, 0.75, z + 0.6), 0.21, 0.04, 4, True)
        m.text("WINE BAR", L / 2, 11.42, 0.36, 0.17, "#d9c27c", L * 0.5)
        for sg in (-1, 1):
            m.fq(P, "#d9c27c", L / 2 + sg * 2.15 - 0.2, L / 2 + sg * 2.15 + 0.2, 11.41, 11.44, 0.168)
        for u in (1.35, L - 1.75):                                             # two flagpoles leaning out over the board
            m.tube(P, "#1a1b1d", (u, 0.1, 12.0), (u, 0.95, 14.0), 0.022, n=4)
            m.face([(u, 0.62, 13.25), (u, 0.93, 13.95), (u + 0.05, 0.88, 13.2)], P, "#4d5a6a")
            m.face([(u + 0.05, 0.88, 13.2), (u, 0.93, 13.95), (u, 0.62, 13.25)], P, "#4d5a6a")
        m.box(P, "#e8e6df", 0.38, 0.4, -1.1, -0.5, 9.2, 10.3, "R")
        m.cyl(P, "#1a1b1e", 0.1, 0.1, 11.9, 19.3, 0.055, n=5)
        for u in (2.2, 4.3):                                                  # two tables on the deck
            m.box(P, "#a29a8c", u - 0.55, u + 0.55, -0.72, -0.12, 9.05, 9.1, "FLRTDK")
            m.box(P, "#1a1b1e", u - 0.04, u + 0.04, -0.46, -0.38, 8.36, 9.05, "FLRK")
    m.chimney(L - 0.7, -3.0, 19.0, 21.4, 1.1, 0.7, "#6d4433", 3)
    pitch(m, [(-1904.5, -86.9), (-1922.3, -69.8), (-1918.9, -66.3), (-1903.0, -81.0)], 14.0, 1.7)


# ------------------------------------------------------------------------------------ B11: the stone front and what stands behind it
def stone2(m):
    L = on(m, (-1900.9, -117.8), (-1896.3, -110.1))         # 8.97 m
    stone, dress, rend = "#d4c096", "#dfceaa", "#d8ccb0"
    G, C1, C2 = 8.15, 12.35, 16.2
    RED, RB = "#8a4b39", "#7d4433"
    B0, B1, B2 = 10.0, 14.3, 18.6                            # back of the stone part, of the red range, of the low lodge

    def part(z0, z1, s, col, near, far, top=ROOF):
        ring = [(u, -near if o > -0.35 else o) for u, o in [m.loc(p) for p in FOOT["B11"]] if not (o > -0.35 and 0.4 < u < m.L - 0.4)]
        ring = _clip(ring, -far)
        ring = [(u, -o) for u, o in _clip([(u, -o) for u, o in ring], near)]
        m.prism(s, col, ring, z0, z1, top)
    part(6.0, 15.2, PL, rend, 0.75, B0)
    part(5.6, 13.9, BR, RED, B0, B1)
    m.roof_o(SL, "#4e5157", 0.2, L - 0.2, -B0, -0.6, 15.2, 2.2, over=0.1, back=(PL, rend))
    # --- shop floor: channelled stone, grey granite foot, a round-headed window either side of the door
    AW = dict(kind="case", frame="#4a2c20", arch=0.78, nx=2, nz=2, rev=0.3, sill="#bfb394")
    wins = [dict(u=1.7, z=9.35, w=1.7, h=1.95, **AW), dict(u=6.95, z=9.35, w=1.7, h=1.95, **AW), dict(u=4.35, z=8.3, w=1.4, h=2.75, arch=0.0, kind=None, rev=0.5, sill=None)]
    m.wall(ST, stone, 0, L, G - 1.3, C1, wins, thick=6.0)
    D = 4.35
    if m.far:
        m.fq(P, "#5a3423", D - 0.65, D + 0.65, 8.2, 11.05, 0.02)
        for u in (1.7, 6.95):
            m.glass(u - 0.8, u + 0.8, 9.4, 11.2, 0.03)
    else:
        for k in range(9):
            z = 9.2 + k * 0.33
            gaps = [(0.85, 2.55), (3.3, 5.4), (6.1, 7.8)] if z < 11.0 else [(1.1, 2.3), (3.3, 5.4), (6.35, 7.55)]
            if z > 11.35:
                gaps = [(3.3, 5.4)]
            x = 0.0
            for a, b in gaps + [(L, L)]:
                m.fq(P, "#a08f6c", x, a, z, z + 0.04, 0.006)
                x = b
        m.fq(P, "#5a3423", D - 0.65, D + 0.65, 8.2, 11.05, -0.48)                 # brown panelled double door
        m.box(P, "#2c1a12", D - 0.02, D + 0.02, -0.48, -0.45, 8.3, 10.3, "FLR")
        for ua, ub in ((D - 0.55, D - 0.1), (D + 0.1, D + 0.55)):
            for za, zb in ((8.5, 9.2), (9.35, 10.2)):
                m.fq(P, "#744631", ua, ub, za, zb, -0.47)
        m.glass(D - 0.6, D + 0.6, 10.4, 10.98, -0.46, True)
        for u in (1.7, 6.95):                                                   # keystone, carved swags, brackets
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.22, 11.35, 11.85, "FLRTD")
            for sg in (-1, 1):
                q = [(u + sg * 0.2, 11.82), (u + sg * 0.5, 11.62), (u + sg * 0.85, 11.62), (u + sg * 1.08, 11.85)]
                for (p0, p1), (ra, rb) in zip(zip(q, q[1:]), ((0.06, 0.11), (0.11, 0.11), (0.11, 0.06))):
                    m.tube(ST, dress, (p0[0], 0.05, p0[1]), (p1[0], 0.05, p1[1]), ra, rb, 6)
                m.box(ST, dress, u + sg * 1.2 - 0.12, u + sg * 1.2 + 0.12, 0, 0.26, 11.85, C1, "FLRD")
                m.box(ST, dress, u + sg * 1.2 - 0.09, u + sg * 1.2 + 0.09, 0, 0.15, 11.5, 11.85, "FLRD")
            # leaves and dried flowers hung round the arch
            m.leaves([(u + 1.03 * math.cos(math.pi * (k - 0.5) / 15), 10.5 + math.sin(math.pi * (k - 0.5) / 15), 0.17) for k in range(17)], 0.02, 7, int(u))
        for sg in (-1, 1):                                                      # hooded doorway on deep brackets
            u = D + sg * 0.95
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.26, G - 1.0, 10.3, "FLRT")
            m.box(ST, dress, u - 0.18, u + 0.18, 0, 0.4, 10.3, 10.5, "FLRTD")
            m.box(ST, dress, u - 0.15, u + 0.15, 0, 0.66, 10.5, 10.8, "FLRTD")
            m.box(ST, dress, u - 0.2, u + 0.2, 0, 0.9, 10.8, 10.95, "FLRTD")
        N = 10
        for k in range(N):
            t0, t1 = math.pi * k / N, math.pi * (k + 1) / N

            def pt(t, r):
                return (D + r * math.cos(t), 10.95 + r * 0.95 * math.sin(t))
            a, b, c, d = pt(t0, 0.82), pt(t1, 0.82), pt(t0, 1.15), pt(t1, 1.15)
            m.face([(c[0], 0.9, c[1]), (d[0], 0.9, d[1]), (b[0], 0.9, b[1]), (a[0], 0.9, a[1])], ST, dress)
            m.face([(c[0], 0, c[1]), (d[0], 0, d[1]), (d[0], 0.9, d[1]), (c[0], 0.9, c[1])], ST, dress)
            m.face([(a[0], 0.9, a[1]), (b[0], 0.9, b[1]), (b[0], 0, b[1]), (a[0], 0, a[1])], ST, stone)
        for u in (0.12, L - 0.12):                                              # stepped blocks at both ends
            for k in range(8):
                m.box(ST, dress, u - 0.12, u + 0.12, 0, 0.06, 9.05 + k * 0.4, 9.05 + k * 0.4 + 0.3, "FLR")
    for a, b in ((0, 3.3), (5.4, L)):
        m.box(P, "#4a4f51", a, b, 0, 0.12, G - 1.3, 8.88, "FLRT")
        m.box(ST, dress, a, b, 0, 0.1, 8.88, 8.98, "FLRTD")
    m.box(P, "#8b8778", D - 0.85, D + 0.85, 0, 0.25, 7.2, 8.24, "FLRT")

    # --- upper storey: a bow of five lights between two windows under small curved heads
    ub0, ub1, dep = 2.35, 6.65, 0.62
    NB = 5

    def arcpts(ex):
        return [(ub0 + (ub1 - ub0) * k / NB, dep * (1 - (2.0 * k / NB - 1) ** 2) + ex) for k in range(NB + 1)]

    def bow(z0, z1, ex, col, faces="FTD", flank=True):
        q = arcpts(ex)
        if flank:
            x = 0.05 if ex > 0.05 else 0.0
            q = [(-x, ex)] + q + [(L + x, ex)]
        for p0, p1 in zip(q, q[1:]):
            if "F" in faces:
                m.face([(p0[0], p0[1], z0), (p1[0], p1[1], z0), (p1[0], p1[1], z1), (p0[0], p0[1], z1)], ST, col)
            if "T" in faces:
                m.face([(p0[0], p0[1], z1), (p1[0], p1[1], z1), (p1[0], -0.3, z1), (p0[0], -0.3, z1)], ST, col)
            if "D" in faces:
                m.face([(p0[0], -0.3, z0), (p1[0], -0.3, z0), (p1[0], p1[1], z0), (p0[0], p0[1], z0)], ST, col)
        if flank:
            m.box(ST, col, 0, L, -0.3, ex, z0, z1, "LR")
    for z0, z1, ex in ((C1, C1 + 0.16, 0.12), (C1 + 0.16, C1 + 0.32, 0.34), (C1 + 0.32, C1 + 0.42, 0.46)):
        bow(z0, z1, ex, dress if ex > 0.2 else stone)
    zb = C1 + 0.42
    z0, z1 = zb + 0.4, C2 - 0.55
    bow(zb, z0, 0.0, stone, "F", False)
    bow(z1, C2, 0.0, stone, "FD", False)
    fl = dict(kind="case", frame="#5a4836", nx=1, nz=2, rev=0.16, sill="#cbbd9b")
    for a, b in ((0.0, ub0), (ub1, L)):
        c = (a + b) / 2
        m.wall(ST, stone, a, b, zb, C2, [dict(u=c, z=zb + 0.42, w=1.05, h=1.95, **fl)], ends=False)
        m.box(ST, dress, a, b, -0.3, 0, zb, C2, "LR")
        if m.far:
            continue
        for sg in (-1, 1):
            m.box(ST, dress, c + sg * 0.66 - 0.09, c + sg * 0.66 + 0.09, 0, 0.09, zb + 0.35, zb + 2.42, "FLR")
        m.box(ST, dress, c - 0.85, c + 0.85, 0, 0.2, zb + 2.42, zb + 2.56, "FLRTD")
        m.plate(ST, dress, [(c - 0.8, zb + 2.56), (c + 0.8, zb + 2.56)] + [(c + 0.8 * math.cos(math.pi * k / 6), zb + 2.56 + 0.34 * math.sin(math.pi * k / 6)) for k in range(1, 6)], 0, 0.16)
        for k in range(8):                                                     # channels
            z = zb + 0.3 + k * 0.36
            for q0, q1 in ((a, c - 0.78), (c + 0.78, b)):
                if q1 - q0 > 0.05:
                    m.fq(P, "#a08f6c", q0, q1, z, z + 0.035, 0.006)
    q = arcpts(0.0)
    for p0, p1 in zip(q, q[1:]):
        m.win += 1
        k = float(m.win)
        zt = z0 + (z1 - z0) * 0.62
        uv = lambda v0, v1: [(k + 0.02, v0), (k + 0.98, v0), (k + 0.98, v1), (k + 0.02, v1)]
        m.face([(p0[0], p0[1] - 0.12, z0), (p1[0], p1[1] - 0.12, z0), (p1[0], p1[1] - 0.12, z1), (p0[0], p0[1] - 0.12, z1)], "rb_glass", "#000000", uv(0, 1))
        if m.far:
            continue
        m.face([(p0[0], p0[1] - 0.02, zt), (p1[0], p1[1] - 0.02, zt), (p1[0], p1[1] - 0.02, zt + 0.12), (p0[0], p0[1] - 0.02, zt + 0.12)], ST, dress)
        for r in range(1, 3):                                                  # lead lines in the top lights only
            z = zt + 0.12 + (z1 - zt - 0.12) * r / 3
            m.face([(p0[0], p0[1] - 0.1, z), (p1[0], p1[1] - 0.1, z), (p1[0], p1[1] - 0.1, z + 0.02), (p0[0], p0[1] - 0.1, z + 0.02)], P, "#4b4a44")
        for r in range(1, 4):
            a = p0[0] + (p1[0] - p0[0]) * r / 4
            b = p0[1] + (p1[1] - p0[1]) * r / 4
            m.box(P, "#4b4a44", a - 0.01, a + 0.01, b - 0.1, b - 0.09, zt + 0.12, z1, "F")
    if not m.far:
        for a in q:
            m.box(ST, dress, a[0] - 0.09, a[0] + 0.09, a[1] - 0.14, a[1] + 0.05, z0, z1, "FLR")
    m.wall(ST, stone, 0, L, C1, C2, [], o=-0.35, thick=6.0) if m.far else None
    for za, zb_, ex in ((C2, C2 + 0.15, 0.1), (C2 + 0.15, C2 + 0.32, 0.36)):
        bow(za, zb_, ex, dress)
    # parapet: piers with urns at both ends, a balustrade that follows the bow, a carved head in the middle
    P0, P1 = C2 + 0.32, C2 + 1.3
    for a, b in ((0.0, 1.5), (L - 1.5, L)):
        m.box(ST, stone, a, b, -0.45, 0.04, P0, P1, "FLRTK")
        m.box(ST, dress, a - 0.05, b + 0.05, -0.5, 0.12, P1, P1 + 0.14, "FLRTDK")
        for u in ((a + 0.3, b - 0.3) if not m.far else ()):
            m.box(ST, dress, u - 0.2, u + 0.2, -0.35, 0.05, P1 + 0.14, P1 + 0.4, "FLRTK")
            m.cyl(ST, dress, u, -0.15, P1 + 0.4, P1 + 0.62, 0.08, 0.2, 7)
            m.cyl(ST, dress, u, -0.15, P1 + 0.62, P1 + 0.9, 0.2, 0.04, 7)
    q = [(1.5, 0.0)] + arcpts(0.02) + [(L - 1.5, 0.0)]
    for p0, p1 in zip(q, q[1:]):
        for za, zb_, e in ((P0, P0 + 0.16, 0.04), (P1 - 0.2, P1, 0.06)):
            m.face([(p0[0], p0[1] + e, za), (p1[0], p1[1] + e, za), (p1[0], p1[1] + e, zb_), (p0[0], p0[1] + e, zb_)], ST, dress)
            m.face([(p0[0], p0[1] + e, zb_), (p1[0], p1[1] + e, zb_), (p1[0], p1[1] - 0.22, zb_), (p0[0], p0[1] - 0.22, zb_)], ST, dress)
            m.face([(p1[0], p1[1] - 0.22, za), (p0[0], p0[1] - 0.22, za), (p0[0], p0[1] - 0.22, zb_), (p1[0], p1[1] - 0.22, zb_)], ST, dress)
        if m.far:
            m.face([(p0[0], p0[1], P0), (p1[0], p1[1], P0), (p1[0], p1[1], P1), (p0[0], p0[1], P1)], ST, "#a89a7c")
            continue
        n = max(2, int((p1[0] - p0[0]) / 0.24))
        for k in range(n):
            t = (k + 0.5) / n
            m.cyl(ST, dress, p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t - 0.08, P0 + 0.16, P1 - 0.2, 0.075, 0.05, 5)
    c, z = L / 2, C2 + 0.32
    out = [(c - 1.45, z), (c + 1.45, z), (c + 1.45, z + 2.0), (c - 1.45, z + 2.0)]
    m.plate(ST, stone, out, -1.1, -0.45)
    m.face([(u, -1.1, v) for u, v in reversed(out)], ST, stone)
    m.box(ST, dress, c - 1.6, c + 1.6, -1.2, -0.3, z + 2.0, z + 2.18, "FLRTDK")
    ped = [(c - 1.55, z + 2.18), (c + 1.55, z + 2.18), (c, z + 3.0)]
    m.plate(ST, dress, ped, -1.1, -0.36)
    m.face([(u, -1.1, v) for u, v in reversed(ped)], ST, dress)
    if not m.far:
        m.fq(P, "#b7a682", c - 1.1, c + 1.1, z + 1.2, z + 1.85, -0.445)
        for k in range(7):                                                     # carved leaves in the panel
            u = c - 0.9 + 0.3 * k
            m.tube(ST, dress, (u, -0.43, z + 1.35), (u + 0.12, -0.38, z + 1.7), 0.11, 0.04, 5)
        for u in (c - 1.5, c, c + 1.5):
            zz = z + (3.0 if u == c else 2.18)
            m.cyl(ST, dress, u, -0.7, zz, zz + 0.2, 0.08, 0.17, 6)
            m.cyl(ST, dress, u, -0.7, zz + 0.2, zz + 0.42, 0.17, 0.03, 6)
        for k in range(9):                                                     # channels round the corner, on the gate side
            zz = 9.2 + k * 0.33
            m.box(P, "#a08f6c", L, L + 0.006, -3.0, 0, zz, zz + 0.04, "R")
        m.box(ST, dress, L, L + 0.12, -B0, 0.0, C1, C1 + 0.4, "RT")
        m.box(ST, dress, L, L + 0.12, -3.0, 0.0, C2, C2 + 0.32, "RT")
    m.box(ST, stone, L - 0.02, L + 0.0, -3.0, 0, G - 1, C2 + 0.32, "R")
    # --- the red two-storey range behind, seen over the low lodge on Corporation Street
    L2 = on(m, (-1880.6, -118.8), (-1885.2, -127.2))        # the back, as seen from Corporation Street (gate side on the left)
    k = 18.1 - B1
    f = -k                                                  # face of the red range in this frame
    m.box(BR, RED, 0.1, L2 - 0.1, f - 0.2, f + 0.02, 13.7, 14.5, "FLRTK")
    m.box(ST, "#cbbd9b", 0.05, L2 - 0.05, f - 0.25, f + 0.08, 14.5, 14.66, "FLRTDK")
    sg_ = [(2.6, 14.6), (6.6, 14.6), (6.5, 15.1), (5.9, 15.45), (5.6, 16.0), (3.6, 16.0), (3.3, 15.45), (2.7, 15.1)]      # shaped gable
    m.plate(BR, RED, sg_, f - 0.35, f + 0.02)
    m.face([(u, f - 0.35, v) for u, v in reversed(sg_)], BR, RED)
    m.box(ST, "#cbbd9b", 3.5, 5.7, f - 0.4, f + 0.08, 16.0, 16.14, "FLRTDK")
    m.fq(P, WHITE, 3.2, 6.0, 11.85, 13.35, f + 0.03)
    for j in range(4):
        m.glass(3.3 + j * 0.67, 3.89 + j * 0.67, 11.95, 13.25, f + 0.045, j == 0)
        if not m.far:
            for t in (12.4, 12.85):
                m.fq(P, WHITE, 3.3 + j * 0.67, 3.89 + j * 0.67, t - 0.015, t + 0.015, f + 0.055)
            m.fq(P, WHITE, 3.58 + j * 0.67, 3.61 + j * 0.67, 11.95, 13.25, f + 0.055)
    m.chimney(L2 - 0.7, f - 1.0, 13.8, 17.4, 0.8, 0.8, RB, 0)
    m.chimney(2.2, f - 2.6, 13.8, 16.6, 0.9, 0.7, RB, 3)
    # small white cupola with a pale green cap on its roof
    m.cyl(P, "#e8e4d8", 4.6, f - 2.2, 13.8, 15.6, 0.62, 0.62, 8)
    m.cyl(P, "#e8e4d8", 4.6, f - 2.2, 15.6, 16.9, 0.42, 0.42, 8)
    m.cyl(P, "#8fae9c", 4.6, f - 2.2, 16.9, 17.5, 0.62, 0.06, 8)
    # --- the lodge: two flat-roofed blocks with a recess between them, each under a deep band of buff stone and a brick
    # coping; then a green fence with a dark gate, and a wall sloping up to the pub
    m.fq(BR, RED, 0.1, L2 - 0.1, 5.6, 13.7, f)
    LB = "#9c6549"
    U0, U1, U2, U3 = 0.0, 2.7, 4.1, 6.9
    for a, b, o in ((U0, U1, 0.0), (U2, U3, 0.0), (U1, U2, -1.5)):
        t = 0.0 if o == 0 else -0.5
        m.box(BR, LB, a, b, f, o, 5.6, 10.05 + t, "FLR")
        m.box(ST, "#c2a878", a - 0.03, b + 0.03, f, o + 0.05, 10.05 + t, 10.72 + t, "FLRTD")
        m.box(BR, LB, a - 0.02, b + 0.02, f, o + 0.03, 10.72 + t, 11.0 + t, "FLRT")
    for a, b in ((U0, U1), (U2, U3)):
        m.box(BR, "#6f3a2c", a, b, 0, 0.06, 5.8, 7.3, "FTLR")
    m.box(BR, LB, U1, U2, -0.25, -0.02, 5.8, 7.75, "FTK")                                  # low wall before the recess
    m.box(ST, "#b7a382", U1, U2, -0.28, 0.01, 7.75, 7.83, "FTDK")
    m.box(BR, LB, U3, L2, -0.25, -0.02, 5.8, 7.35, "FTK")
    for a, b, c in ((U3 + 0.02, U3 + 0.75, "#66785c"), (U3 + 0.8, U3 + 1.45, "#22282a"), (U3 + 1.5, U3 + 2.1, "#66785c")):
        m.box(P, c, a, b, -0.17, -0.1, 7.35 if c != "#22282a" else 6.6, 8.75, "FLRTK")
        for k in range(1, 6 if not m.far else 1):
            x = a + (b - a) * k / 6
            m.fq(P, "#4c5b45" if c != "#22282a" else "#121618", x - 0.008, x + 0.008, 7.4, 8.7, -0.096)
    slope = [(U3 + 1.55, 7.35), (L2, 7.35), (L2, 11.0), (L2 - 0.2, 11.0), (U3 + 1.55, 8.9)]
    m.plate(BR, LB, slope, -0.3, 0.0)
    m.face([(u, -0.3, v) for u, v in reversed(slope)], BR, LB)
    m.bar(BR, "#7d4433", (U3 + 1.5, 8.94), (L2 - 0.2, 11.04), 0.12, -0.36, 0.05)
    for u, w, z, of in ((3.45, 0.7, 8.1, -1.5), (5.5, 0.95, 7.95, 0.0)):
        h = 1.4 if of else 1.65
        m.box(BR, "#a5604a", u - w / 2 - 0.12, u + w / 2 + 0.12, of, of + 0.03, z + h + 0.05, z + h + 0.3, "FLRT")
        m.fq(P, WHITE, u - w / 2 - 0.05, u + w / 2 + 0.05, z - 0.08, z + h + 0.07, of + 0.02)
        m.glass(u - w / 2 + 0.05, u + w / 2 - 0.05, z, z + h / 2 - 0.03, of + 0.03)
        m.glass(u - w / 2 + 0.05, u + w / 2 - 0.05, z + h / 2 + 0.03, z + h, of + 0.03, False)


MODELS2 = [("sw_terrace", [terrace]), ("sw_gables", [gables2]), ("sw_hotel", [bull2]), ("sw_bar", [bar35]), ("sw_castle", [castle_rest, timber_house, weatherboard]), ("sw_stone", [stone2])]

try:
    lines = []
    for name, fns in MODELS2:
        m = M2()
        for f in fns:
            f(m)
        lines += rb_common.export(name, [(name, m)], ORIGIN)
    far = []
    for name, fns in MODELS2:
        m = M2(far=True)
        for f in fns:
            f(m)
        far.append((name + "_far", m))
    lines += rb_common.export("sw_far", far, ORIGIN)
    with open(LOG, "w") as f:
        f.write("\n".join(lines) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write(traceback.format_exc() + "\nDONE\n")