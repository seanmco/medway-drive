# Rochester Airport: hangars, tower and club buildings on the mapped outlines of tile -2_4, and the airfield's furniture.
# Looks are our own, names on them invented; nothing here is a copy of the real buildings beyond outline and height.
#
# Every building is written near (<name>.glb), middle (_lod1) and far (_lod2), made round the middle of its outline (AT) and
# already turned as it stands, so the game only puts it at (x, ground, z): scripts/airfield.gd BUILDINGS has the same places.
# Here x and f of air_common are the game's x and z.
#
# Run: blender-launcher.exe --background --python tools/blender/air_buildings.py -- <log file> [preview folder] [only this name]
import sys, os, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import air_common
importlib.reload(air_common)
from air_common import *

HANGAR_A = [(-1833.9, 4686.6), (-1839.8, 4779.6), (-1809.7, 4781.5), (-1803.8, 4688.5)]
HANGAR_B = [(-1777.6, 4802.1), (-1805.3, 4801.6), (-1806.1, 4842.6), (-1778.4, 4843.2)]
HANGAR_C = [(-1625.2, 4623.1), (-1604.0, 4625.4), (-1601.7, 4603.9), (-1622.8, 4601.6)]
TOWER = [(-1803.6, 4668.3), (-1791.6, 4668.8), (-1791.8, 4674.9), (-1786.4, 4675.1), (-1786.6, 4680.2), (-1789.5, 4680.1), (-1789.5, 4682.3), (-1800.9, 4681.8), (-1800.6, 4675.2), (-1803.9, 4675.0)]
CLUB = [(-1819.2, 4675.1), (-1803.4, 4676.0), (-1803.6, 4679.8), (-1819.4, 4678.9)]
SCHOOL = [(-1841.6, 4665.8), (-1822.0, 4667.0), (-1822.2, 4671.6), (-1835.6, 4670.8), (-1835.5, 4668.9), (-1841.7, 4668.5)]
CAFE = [(-1704.3, 4646.4), (-1705.5, 4661.5), (-1722.1, 4660.3), (-1722.3, 4662.9), (-1725.9, 4662.6), (-1725.7, 4660.1), (-1730.0, 4659.7), (-1730.3, 4662.4), (-1737.9, 4661.8), (-1737.7, 4659.4),
        (-1749.8, 4658.5), (-1748.7, 4645.2), (-1736.4, 4646.1), (-1716.8, 4647.6), (-1716.6, 4645.4)]
AT = {"hangar_a": (-1821.8, 4734.05), "hangar_b": (-1791.85, 4822.4), "hangar_c": (-1613.4, 4613.5), "tower": (-1795.0, 4675.0), "club": (-1811.4, 4677.45), "school": (-1832.0, 4668.6), "cafe": (-1727.0, 4654.0)}


class Frame:
    """A building's own directions: u along it, v across, from the middle of a four-cornered outline."""

    def __init__(self, q):
        a, b = q[0], q[1]
        self.L = math.dist(a, b)
        self.W = math.dist(b, q[2])
        self.u = ((b[0] - a[0]) / self.L, (b[1] - a[1]) / self.L)
        self.v = ((q[2][0] - b[0]) / self.W, (q[2][1] - b[1]) / self.W)
        self.yaw = math.atan2(self.u[1], self.u[0])

    def __call__(self, u, v, h):
        return (self.u[0] * u + self.v[0] * v, self.u[1] * u + self.v[1] * v, h)

    def box(self, p, key, u, v, h, su, sv, sh):
        c = self(u, v, h)
        # +v may lie on either side of u: a box is the same both ways round
        return p.box(key, c[0], c[1], h, su, sv, sh, yaw=self.yaw)


def text(part, key, s, size, at, right, thick=0.03, res=2):
    """Flat raised letters standing upright: `at` the middle of the line, `right` the reading direction (x, z)."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.extrude = thick / 2
    cu.resolution_u = res
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    n = math.hypot(*right)
    r = (right[0] / n, right[1] / n)
    out = (-r[1], r[0])                              # towards the reader: f grows to his front when he reads along +x
    pts = [(at[0] + v.co.x * r[0] + v.co.z * out[0], at[1] + v.co.x * r[1] + v.co.z * out[1], at[2] + v.co.y) for v in me.vertices]
    part.add(pts, [tuple(p.vertices) for p in me.polygons], key)
    bpy.data.objects.remove(ob, do_unlink=True)


def hangar(q, eave, ridge, lod, number, door, open_w=0.0, wall="clad_a", trim="clad_b"):
    """door: 'end' (at the -u gable) or 'side' (along +v). open_w > 0: the doors are run back and the inside is made."""
    F = Frame(q)
    L, W = F.L / 2, F.W / 2
    b = Part("body")
    low = -1.6                                        # the ground falls away: the plinth goes down into it
    inner = open_w > 0 and lod == 0
    dw = open_w / 2 if open_w else 0
    dh = eave - 0.5
    # long walls: brick to 1.4 m, sheets above
    for s in (-1, 1):
        for z0, z1, k in ((low, 1.4, "brick"), (1.4, eave, wall)):
            b.add([F(-L, s * W, z0), F(L, s * W, z0), F(L, s * W, z1), F(-L, s * W, z1)], [(0, 1, 2, 3)], k)
    for s in (-1, 1):
        if open_w and s < 0:
            for t in (-1, 1):
                b.add([F(-L, t * dw, low), F(-L, t * W, low), F(-L, t * W, eave), F(-L, t * dw, eave)], [(0, 1, 2, 3)], wall)
            b.add([F(-L, -W, eave), F(-L, W, eave), F(-L, 0, ridge)], [(0, 1, 2)], wall)
            b.add([F(-L, -dw, dh), F(-L, dw, dh), F(-L, dw, eave), F(-L, -dw, eave)], [(0, 1, 2, 3)], trim)
        else:
            b.add([F(s * L, -W, low), F(s * L, W, low), F(s * L, W, 1.4), F(s * L, -W, 1.4)], [(0, 1, 2, 3)], "brick")
            b.add([F(s * L, -W, 1.4), F(s * L, W, 1.4), F(s * L, W, eave), F(s * L, 0, ridge), F(s * L, -W, eave)], [(0, 1, 2, 3, 4)], wall)
    ov = 0.35 if lod < 2 else 0.0
    k = (ridge - eave) / W
    for s in (-1, 1):
        a = [F(-L - ov, s * (W + ov), eave - ov * k + .05), F(L + ov, s * (W + ov), eave - ov * k + .05), F(L + ov, 0, ridge + .05), F(-L - ov, 0, ridge + .05)]
        b.add(a, [(0, 1, 2, 3)], "roofsheet")
        if lod < 2:
            for z, y in ((0.14, W + ov),):
                F.box(b, trim, 0, s * y, eave - ov * k - .06, 2 * (L + ov), .12, z)             # gutter
            n = max(3, int(F.L / 9))
            for i in range(n):                                                                # rooflights
                u = -L + F.L * (i + .5) / n
                p = [F(u - .6, s * (W * .82), eave + k * W * .18 + .085), F(u + .6, s * (W * .82), eave + k * W * .18 + .085), F(u + .6, s * W * .2, ridge - k * W * .2 + .085), F(u - .6, s * W * .2, ridge - k * W * .2 + .085)]
                b.add(p, [(0, 1, 2, 3)], "rooflight")
    if lod < 2:
        F.box(b, trim, 0, 0, ridge + .02, 2 * (L + ov), .5, .1)                                # ridge piece
        for s in (-1, 1):                                                                     # barge boards
            for t in (-1, 1):
                b.tube(trim, F(s * (L + ov), t * (W + ov), eave - ov * k), F(s * (L + ov), 0, ridge), .11, 4)
        for s in (-1, 1):
            for t in (-1, 1):
                b.tube(trim, F(s * (L - .3), t * (W + .12), 0), F(s * (L - .3), t * (W + .12), eave), .06, 6)
        # doors
        leaves = max(4, int((F.W if door == "end" else 60) / 4.5) // 2 * 2)
        if door == "end":
            span = (W - 1.2) * 2
            lw = span / leaves
            for i in range(leaves):
                v = -span / 2 + lw * (i + .5)
                off = .12 + .12 * (i % 2)
                if open_w:                                                                    # run back to both sides
                    side = -1 if i < leaves / 2 else 1
                    v = side * (dw + lw / 2 + .05)
                    off = .12 + .09 * (i if i < leaves / 2 else leaves - 1 - i)
                F.box(b, trim, -L - off, v, .06, .07, lw - .04, dh)
                if lod == 0:
                    for d in (-.5, 0, .5):
                        F.box(b, "#dfe2e4", -L - off - .045, v + d * (lw - .2), .1, .03, .08, dh - .1)
                    F.box(b, "window", -L - off - .04, v, dh * .62, .02, lw * .7, dh * .16)
            F.box(b, "#3c4146", -L - .25, 0, dh + .06, .45, F.W * (.98 if not open_w else 1.0), .3)
            if open_w:                                                                        # a ramp up to the floor
                q = [F(-L - x, s * (W - .3), h) for x, h in ((0, .05), (6.0, -.85), (6.0, -2.0), (0, -2.0)) for s in (-1, 1)]
                b.add(q, [(0, 1, 3, 2), (2, 3, 5, 4), (0, 2, 4, 6), (1, 3, 5, 7)], "conc")
            else:
                F.box(b, "conc", -L - 1.2, 0, -.5, 2.6, F.W - 1, .54)
        else:
            for bay in range(3):
                c = -L + F.L * (bay + .5) / 3
                for i in range(6):
                    lw = 3.7
                    u = c - 9.25 + lw * i
                    off = .12 + .12 * (i % 2)
                    F.box(b, trim, u, W + off, .06, lw - .04, .07, dh * .78)
                    if lod == 0:
                        for d in (-.5, 0, .5):
                            F.box(b, "#dfe2e4", u + d * (lw - .2), W + off + .045, .1, .08, .03, dh * .78 - .1)
                        F.box(b, "window", u, W + off + .04, dh * .5, lw * .7, .02, dh * .12)
                F.box(b, "#3c4146", c, W + .25, dh * .78 + .06, 24, .45, .3)
                F.box(b, "conc", c, W + 1.3, -.5, 23, 2.6, .54)
        # windows along the long walls, a small door, wall lamps
        for s in ((-1, 1) if door == "end" else (-1,)):
            n = max(2, int(F.L / 5))
            for i in range(n):
                u = -L + F.L * (i + .5) / n
                F.box(b, "window", u, s * (W + .02), 2.0, 2.2, .05, 1.1)
                if lod == 0:
                    for d in (-1.1, 0, 1.1):
                        F.box(b, "#e8e8e4", u + d, s * (W + .05), 1.97, .07, .06, 1.16)
                    for d in (0, 1.1):
                        F.box(b, "#e8e8e4", u, s * (W + .05), 1.97 + d, 2.27, .06, .07)
        if lod == 0:
            du = -L + F.L * (max(2, int(F.L / 5)) // 2 + 1) / max(2, int(F.L / 5))
            F.box(b, "#3d5a48", du, -(W + .03), .0, 1.0, .06, 2.1)
            F.box(b, "#e8e8e4", du, -(W + .02), .0, 1.16, .05, 2.2)
            for i in range(3):
                b.lathe("metal", F(-L * .6 + i * L * .6, 0, ridge + .05), (0, 0, 1), [(0, .35), (.35, .35), (.4, .55), (.6, .55), (.75, .05)], 12)
            r = F.v if door == "end" else (-F.u[0], -F.u[1])
            # the reader stands outside: pick the direction whose left hand points away from the wall
            out = (-F.u[0], -F.u[1]) if door == "end" else F.v
            if (-r[1]) * out[0] + r[0] * out[1] < 0:
                r = (-r[0], -r[1])
            if door == "end":
                at = F(-L - .04, 0, eave + (ridge - eave) * .36)
                b.lathe("#f4f4f0", at, (out[0], out[1], 0), [(0, (ridge - eave) * .3), (.04, (ridge - eave) * .3)], 24)
                text(b, "#1c2126", number, (ridge - eave) * .42, F(-L - .1, 0, eave + (ridge - eave) * .37), r)
            else:
                text(b, "#1c2126", "HANGAR " + number, 1.1, F(0, W + .08, eave - .8), r)
    if inner:
        F.box(b, "conc", 0, 0, -.45, F.L - .1, F.W - .1, .5)
        n = 5
        for i in range(n):
            u = -L + .5 + (F.L - 1) * i / (n - 1)
            for s in (-1, 1):
                F.box(b, "#8a3a2c", u, s * (W - .25), 0, .16, .3, eave - .1)
                b.tube("#8a3a2c", F(u, s * (W - .25), eave - .15), F(u, 0, ridge - .2), .13, 4)
            if i % 2:
                for s in (-1, 1):
                    F.box(b, "#d8dadb", u, s * W * .45, eave + .35, 1.5, .18, .06)
                    F.box(b, "lamp_white", u, s * W * .45, eave + .32, 1.4, .1, .03)
        # a bench, shelves, a trolley and drums along the back
        F.box(b, "timber", L - .6, -W * .3, .05, .7, 5, .85)
        F.box(b, "#6f757a", L - .4, -W * .3, 1.4, .3, 5, .05)
        for i in range(6):
            F.box(b, ["#a3402c", "#2c4f8c", "#d8b030", "#3a3d40"][i % 4], L - .4, -W * .3 - 2.2 + i * .8, 1.45, .25, .3, .28)
        for i in range(3):
            c = F(L - .8, W * .55 + i * .75, .05)
            b.lathe("#2c4f8c", c, (0, 0, 1), [(0, .29), (.88, .29)], 14)
        F.box(b, "#b8231c", L - 2.2, W * .72, .35, 1.1, .6, .5)
    b.make(30)


def outline(name, ring_w, at, h, lod, wall="render", plinth="brick", roof="felt", parapet=.35, win=(2.8, 1.5, 1.05, 1.2), doors=(), sign=None, low=-1.2, band=None):
    """A flat-roofed building on an outline. win: (one window every so many metres, width, sill, height); doors: edges with a door in the middle."""
    b = Part("body")
    r = [(p[0] - at[0], p[1] - at[1]) for p in ring_w]
    area = sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))
    if area < 0:
        r.reverse()
    n = len(r)
    top = h + (parapet if lod < 2 else 0)
    for z0, z1, k in ((low, .35, plinth), (.35, top, wall)):
        b.add([(p[0], p[1], z) for z in (z0, z1) for p in r], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], k)
    b.add([(p[0], p[1], h) for p in r], [tuple(range(n))], roof)
    for i in range(n):
        a, c = r[i], r[(i + 1) % n]
        d = math.dist(a, c)
        t = ((c[0] - a[0]) / d, (c[1] - a[1]) / d)
        o = (t[1], -t[0])                                 # outwards, for a ring that runs x towards z
        yaw = math.atan2(t[1], t[0])
        def on(s, out, z):
            return (a[0] + t[0] * s + o[0] * out, a[1] + t[1] * s + o[1] * out, z)
        if lod < 2:
            m = on(d / 2, 0, 0)
            b.box("#d9dbda" if band is None else band, m[0], m[1], top - .02, d + .16, .3, .1, yaw)     # coping
        if lod == 2 or d < 2.4:
            continue
        cnt = max(1, int(d / win[0]))
        for j in range(cnt):
            s = d * (j + .5) / cnt
            door = i in doors and j == cnt // 2
            w, z0, hh = (1.0, .05, 2.1) if door else (min(win[1], d / cnt - .5), win[2], win[3])
            if w < .5:
                continue
            q = on(s, .02, 0)
            b.box("#3d5a48" if door else "window", q[0], q[1], z0, w, .06, hh, yaw)
            if lod == 0:
                for e in (-w / 2, w / 2) + (() if door else (0,)):
                    q = on(s + e, .045, 0)
                    b.box("#f0f0ec", q[0], q[1], z0, .07, .07, hh, yaw)
                q = on(s, .045, 0)
                b.box("#f0f0ec", q[0], q[1], z0 + hh, w + .07, .07, .07, yaw)
                q = on(s, .08, 0)
                if not door:
                    b.box("#c9c9c2", q[0], q[1], z0 - .07, w + .2, .2, .07, yaw)
                else:
                    b.box("conc", q[0], q[1], -.3, 1.6, 1.1, .34, yaw)
                    q = on(s, .5, 0)
                    b.box("#3c4146", q[0], q[1], z0 + hh + .18, 1.7, 1.0, .08, yaw)              # canopy
        if lod == 0 and sign and sign[0] == i:
            q = on(d / 2 if len(sign) < 4 else sign[3], .06, h - .1)
            w = len(sign[1]) * sign[2] * .72 + .6
            b.box("#22303c", q[0], q[1], h - .1 - sign[2] * .8, w, .08, sign[2] * 1.6, yaw)
            q = on(d / 2 if len(sign) < 4 else sign[3], .115, h - .1)
            text(b, "#f2eee0", sign[1], sign[2], (q[0], q[1], h - .1), (-t[0], -t[1]) if (o[0] * -(-t[1]) + o[1] * -t[0]) > 0 else t)
    return b


def tower(lod):
    at = AT["tower"]
    b = outline("tower", TOWER, at, 3.0, lod, doors=(5, 8), sign=(0, "AIRFIELD CONTROL", .42))
    # stair block and glass room above, on the wide part of the outline
    c = (-1795.4 - at[0], 4675.2 - at[1])
    b.box("render", c[0], c[1], 3.0, 6.4, 6.4, 1.5, .03)
    n = 8
    lo, hi, zl, zh = 3.25, 3.75, 4.5, 6.3
    def octo(r, z):
        return [(c[0] + r / math.cos(math.pi / 8) * math.cos(math.pi * (2 * i + 1) / 8), c[1] + r / math.cos(math.pi / 8) * math.sin(math.pi * (2 * i + 1) / 8), z) for i in range(n)]
    walk = octo(4.6, 4.42) + octo(4.6, 4.56)
    b.add(walk, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n)), tuple(range(n, 2 * n))], "conc")
    g = octo(lo, zl) + octo(hi, zh)
    b.add(g, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "glass" if lod == 0 else "window")
    if lod == 0:
        for i in range(n):
            b.tube("#e8e8e4", g[i], g[n + i], .07, 6)
            p, q = octo(4.5, 4.56), octo(4.5, 5.55)
            b.tube("#e8e8e4", p[i], q[i], .025, 5)
            for z in (5.0, 5.55):
                e = octo(4.5, z)
                b.tube("#e8e8e4", e[i], e[(i + 1) % n], .025, 5)
        b.box("timber", c[0], c[1] - 1.6, 4.56, 4.6, .7, .8, .03)                                 # the controllers' desk, facing the field
        for d in (-1.4, 0, 1.4):
            b.box("#15181b", c[0] + d, c[1] - 1.75, 5.36, .6, .06, .4, .03)
            b.box("#3a7fae", c[0] + d, c[1] - 1.715, 5.39, .54, .01, .34, .03)
            b.box("#33363a", c[0] + d, c[1] - .7, 4.56, .5, .5, .5, .03)
    ro = octo(4.15, 6.3) + octo(4.15, 6.5)
    b.add(ro, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n)), tuple(range(n, 2 * n))], "#d9dbda")
    if lod < 2:
        b.tube("#8d9296", (c[0] + 1.5, c[1] + 1.5, 6.5), (c[0] + 1.5, c[1] + 1.5, 10.2), .05, 6, .025)
        b.tube("#8d9296", (c[0] - 2, c[1] + 1, 6.5), (c[0] - 2, c[1] + 1, 8.6), .03, 6)
        b.lathe("lamp_beacon", (c[0], c[1], 6.5), (0, 0, 1), [(0, .16), (.22, .15), (.3, .04)], 12)
    if lod == 0:
        for z in (8.6, 9.2, 9.8):
            b.box("#8d9296", c[0] + 1.5, c[1] + 1.5, z, 1.1, .03, .03, .4)
        q = (-1800.6 - at[0], 4679.0 - at[1])
        for i in range(8):                                                                    # outside stairs to the walkway
            b.box("#6d7276", q[0] - .55, q[1] - 2.6 + i * .42, .18 + i * .36, 1.0, .44, .05)
        for s in (-1.05, -.05):
            b.tube("#e8e8e4", (q[0] + s, q[1] - 2.8, 1.0), (q[0] + s, q[1] + .5, 3.9), .025, 5)
        b.box("#6d7276", q[0] + .3, q[1] + .95, 3.0, 2.7, 1.1, .06)
    b.make(30)


def club(lod):
    b = outline("club", CLUB, AT["club"], 2.75, lod, wall="timber", plinth="conc", parapet=.12, win=(2.6, 1.6, .95, 1.15), doors=(0,), sign=(0, "ESTUARY FLYING CLUB", .36), low=-1.0)
    if lod == 0:
        for i, dx in enumerate((-6, -3.6, 4.2)):                                             # benches in front
            b.box("timber", dx, -3.2 + dx * .057, .42, 1.6, .4, .05, .057)
            for s in (-.6, .6):
                b.box("#3a3d40", dx + s, -3.2 + dx * .057, .0, .08, .34, .42, .057)
    b.make(30)


def school(lod):
    outline("school", SCHOOL, AT["school"], 2.9, lod, wall="brick", plinth="brick", parapet=.15, win=(3.0, 1.4, 1.0, 1.15), doors=(0,), sign=(0, "FLIGHT TRAINING", .36), low=-1.4).make(30)


def cafe(lod):
    b = outline("cafe", CAFE, AT["cafe"], 3.3, lod, win=(2.7, 2.0, .7, 1.7), doors=(11, 5), sign=(12, "THE WINDSOCK CAFE", .55), low=-1.4, band="#2c4f8c")
    if lod == 0:                                                                              # tables on the apron side
        for i in range(5):
            x, z = -14 + i * 4.4, -10.2 - (-14 + i * 4.4) * .075
            b.box("timber", x, z, .72, 1.7, .75, .05)
            for s in (-.72, .72):
                b.box("timber", x, z + s, .43, 1.7, .26, .05)
                b.box("timber", x + s * .9, z, .0, .08, 1.6, .06)
                b.box("timber", x + s * .9, z, .0, .08, .1, .74)
            if i % 2 == 0:
                b.tube("#e8e8e4", (x, z, .7), (x, z, 2.3), .025, 6)
                b.lathe(["#c8202a"], (x, z, 1.95), (0, 0, 1), [(0, 1.35), (.45, .03)], 8, False)
    b.make(30)


# ------------------------------------------------------------------ furniture
def windsock(lod):
    b = Part("body")
    b.tube("#e8e8e4", (0, 0, -.6), (0, 0, 6.1), .07, 10, .045)
    b.box("conc", 0, 0, -.5, .8, .8, .56)
    b.lathe("lamp_beacon", (0, 0, 6.1), (0, 0, 1), [(0, .06), (.1, .05), (.14, .01)], 8)
    b.make()
    s = Part("sock", (0, 0, 5.75))
    s.tube("metal", (0, 0, 5.75), (0, .28, 5.75), .02, 6)
    prof, keys = [], []
    for i in range(6):
        prof.append((.25 + i * .52, .42 - i * .045))
        keys.append("sock" if i % 2 == 0 else "#f0ede4")
    s.lathe(keys[:-1], (0, 0, 5.75), (0, 1, 0), prof, 16, False)
    s.lathe("metal", (0, .25, 5.75), (0, 1, 0), [(0, .43), (.03, .43), (.03, .41)], 16, False)
    s.make()


def fuel_point(lod):
    b = Part("body")
    b.box("conc", 0, 0, -.6, 9, 4.6, .66)
    for x, z, sx, sz in ((0, 2.2, 9, .2), (0, -.4, 9, .2), (-4.4, .9, .2, 2.7), (4.4, .9, .2, 2.7)):
        b.box("brick", x, z, .06, sx, sz, .6)
    b.lathe("#eceae2", (-3.4, .9, 1.75), (1, 0, 0), [(0, .35), (.12, .85), (.4, 1.05), (6.4, 1.05), (6.68, .85), (6.8, .35)], 24)
    b.lathe("#2c4f8c", (-1.2, .9, 1.75), (1, 0, 0), [(0, 1.062), (.5, 1.062)], 24, False)
    for x in (-2.2, 2.2):
        b.box("#6d7276", x, .9, .06, .3, 1.6, .85)
    b.lathe("metal", (0, .9, 2.75), (0, 0, 1), [(0, .3), (.18, .3)], 12)
    b.box("#c8202a", 1.2, -1.2, .06, .9, .5, 1.5)                                              # pump
    b.box("#101214", 1.2, -1.46, 1.05, .6, .03, .3)
    b.box("#d8e8d0", 1.2, -1.48, 1.1, .5, .01, .12)
    b.lathe("#1a1a1c", (.4, -1.2, .75), (0, -1, 0), [(0, .32), (.1, .32), (.1, .16), (.24, .16), (.24, .32), (.34, .32)], 16)
    b.tube("#1a1a1c", (.4, -1.5, .44), (1.0, -1.55, .12), .025, 6)
    b.box("#d8b030", -.7, -1.3, .06, .35, .35, .7)                                             # spill kit
    b.lathe("#c8202a", (-1.4, -1.35, .06), (0, 0, 1), [(0, .09), (.5, .09), (.58, .03)], 10)       # extinguisher
    for x in (-4, -2, 2.4, 4.1):
        b.lathe("board_y", (x, -2.0, -.1), (0, 0, 1), [(0, .07), (1.05, .07)], 10)
    for x in (-3, 3):
        b.tube("#8d9296", (x, -.6, .0), (x, -.6, 3.3), .05, 6)
    b.box("#22303c", 0, -.62, 3.0, 6.6, .08, .62)
    text(b, "#f2eee0", "AVIATION FUEL", .42, (0, -.68, 3.31), (-1, 0))
    b.box("#f4f4f0", -1.9, -.52, 1.0, .9, .03, .5)
    text(b, "#c8202a", "NO SMOKING", .13, (-1.9, -.55, 1.25), (-1, 0), .01)
    b.box("lamp_white", 0, -.9, 3.62, 1.2, .2, .06)
    b.make(30)


def fence(lod):
    b = Part("body")
    b.tube("#7d8387", (-1.5, 0, -.5), (-1.5, 0, 2.0), .035, 6)
    b.tube("#7d8387", (-1.5, 0, 1.98), (-1.5, -.25, 2.25), .025, 5)
    for z in (.08, 1.95):
        b.tube("#7d8387", (-1.5, 0, z), (1.5, 0, z), .018, 4)
    for k in (0.08, .17, .25):
        b.tube("#7d8387", (-1.5, -k, 1.98 + k), (1.5, -k, 1.98 + k), .006, 3)
    b.add([(-1.5, 0, .05), (1.5, 0, .05), (1.5, 0, 1.95), (-1.5, 0, 1.95)], [(0, 1, 2, 3)], "wire")
    b.make()


def gate(lod):
    b = Part("body")
    for s in (-1, 1):
        b.box("#5a6166", s * 4.1, 0, -.5, .16, .16, 2.8)
    b.box("board_y", 4.75, -.2, 0, .3, .25, 1.15)
    b.make()
    for s, n in ((1, "gate_l"), (-1, "gate_r")):
        p = Part(n, (s * 4.0, 0, 0))
        for z in (.12, 1.05, 2.0):
            p.tube("#5a6166", (s * 4.0, 0, z), (s * .05, 0, z), .035, 6)
        for i in range(3):
            x = s * (.05 + i * 1.95)
            p.tube("#5a6166", (x, 0, .12), (x, 0, 2.0), .035, 6)
        p.add([(s * 4, 0, .12), (s * .05, 0, .12), (s * .05, 0, 2), (s * 4, 0, 2)], [(0, 1, 2, 3)], "wire")
        p.box("#f4f4f0", s * 2, -.05, 1.25, 1.3, .02, .55)
        text(p, "#c8202a", "AIRFIELD", .2, (s * 2, -.07, 1.63), (-1, 0), .01)
        text(p, "#1c2126", "LOOK OUT FOR AIRCRAFT", .085, (s * 2, -.07, 1.4), (-1, 0), .01)
        p.make()


def board(name):
    """Runway numbers (white on red) and taxiway letters (black on yellow) on a low board, read from both sides."""
    def f(lod):
        b = Part("body")
        num = name[0].isdigit()
        w = .75 * len(name) + .5
        b.box("#c8202a" if num else "board_y", 0, 0, .28, w, .16, .85)
        for x in (-w / 2 + .15, w / 2 - .15):
            b.box("#3a3d40", x, 0, -.3, .08, .08, .6)
        b.box("#1c2126", 0, 0, .26, w + .06, .2, .05)
        for s in (-1, 1):
            text(b, "#f6f6f2" if num else "board_k", name, .8, (0, s * .09, .7), (-1, 0) if s < 0 else (1, 0), .02)
        b.make()
    return f


def light(key):
    def f(lod):
        b = Part("body")
        b.lathe("#e0a020", (0, 0, -.15), (0, 0, 1), [(0, .05), (.35, .05), (.35, .1), (.4, .1)], 8)
        b.lathe(key, (0, 0, .25), (0, 0, 1), [(0, .085), (.1, .08), (.16, .02)], 10)
        b.make()
    return f


def flood(lod):
    b = Part("body")
    b.tube("#8d9296", (0, 0, -.6), (0, 0, 9), .12, 8, .07)
    b.box("#8d9296", 0, 0, 8.9, 1.8, .1, .1)
    for x in (-.65, .65):
        b.box("#3a3d40", x, .12, 8.75, .5, .18, .36, 0, .5)
        b.box("lamp_white", x, .2, 8.74, .42, .05, .3, 0, .5)
    b.make()


# ------------------------------------------------------------------ the two grass strips: Stoke and Farthing Corner
# Mapped outlines turned so that the first edge is the back (sheds) or runs away from the door (hangar()).
SHEDS = {"stoke_a": [(7189.2, -6169.7), (7217.5, -6188.7), (7222.5, -6181.2), (7193.8, -6163.3)],
         "stoke_b": [(7163.0, -6152.6), (7178.1, -6163.1), (7183.6, -6155.4), (7168.5, -6144.8)],
         "stoke_c": [(7122.1, -6124.9), (7150.3, -6144.9), (7155.0, -6138.4), (7126.8, -6118.4)],
         "stoke_d": [(7041.1, -6063.2), (7086.1, -6100.1), (7091.4, -6093.7), (7046.4, -6056.8)],
         "stoke_e": [(7112.8, -6118.9), (7094.8, -6105.4), (7099.4, -6099.4), (7117.4, -6112.9)]}
FARTHING_A = [(4678.2, 6272.8), (4649.9, 6274.3), (4648.7, 6251.7), (4677.0, 6250.2)]
FARTHING_B = [(4709.0, 6247.3), (4708.9, 6233.7), (4724.2, 6233.6), (4724.3, 6247.2)]


def shed(q, lod, wall, trim, eave=3.3, ridge=4.5):
    """A long low hangar in sheet metal, its sliding doors all along the front (+v). Few faces."""
    F = Frame(q)
    L, W = F.L / 2, F.W / 2
    b = Part("body")
    low = -1.4
    for s in (-1, 1):
        b.add([F(-L, s * W, low), F(L, s * W, low), F(L, s * W, eave), F(-L, s * W, eave)], [(0, 1, 2, 3)], wall)
        b.add([F(s * L, -W, low), F(s * L, W, low), F(s * L, W, eave), F(s * L, 0, ridge), F(s * L, -W, eave)], [(0, 1, 2, 3, 4)], wall)
    ov = .25 if lod < 2 else 0.0
    k = (ridge - eave) / W
    for s in (-1, 1):
        b.add([F(-L - ov, s * (W + ov), eave - ov * k + .04), F(L + ov, s * (W + ov), eave - ov * k + .04), F(L + ov, 0, ridge + .04), F(-L - ov, 0, ridge + .04)], [(0, 1, 2, 3)], "roofsheet")
    if lod < 2:
        n = max(2, round(F.L / 4.6))
        lw = (F.L - 1.0) / n
        for i in range(n):
            u = -L + .5 + lw * (i + .5)
            off = .08 + .09 * (i % 2)
            F.box(b, trim, u, W + off, .05, lw - .06, .06, eave - .45)
            if lod == 0:
                for d in (-.5, 0, .5):
                    F.box(b, "#dfe2e4", u + d * (lw - .25), W + off + .04, .1, .06, .03, eave - .55)
        F.box(b, "#3c4146", 0, W + .17, eave - .38, F.L - .5, .34, .2)                       # the rail the doors hang on
        F.box(b, "conc", 0, W + .8, -.5, F.L - .6, 1.7, .53)
        for s in (-1, 1):
            b.tube(trim, F(s * (L + ov), -W - ov, eave - ov * k), F(s * (L + ov), 0, ridge), .07, 4)
            b.tube(trim, F(s * (L + ov), W + ov, eave - ov * k), F(s * (L + ov), 0, ridge), .07, 4)
    b.make(30)


def hut(lod):
    """The flyers' hut of a grass strip: timber, 8 by 4 m, its front and bench towards +z."""
    b = Part("body")
    L, W, e, r = 4.0, 2.0, 2.3, 3.1
    for s in (-1, 1):
        b.add([(-L, s * W, -.9), (L, s * W, -.9), (L, s * W, .15), (-L, s * W, .15)], [(0, 1, 2, 3)], "brick")
        b.add([(-L, s * W, .15), (L, s * W, .15), (L, s * W, e), (-L, s * W, e)], [(0, 1, 2, 3)], "timber")
        b.add([(s * L, -W, -.9), (s * L, W, -.9), (s * L, W, e), (s * L, 0, r), (s * L, -W, e)], [(0, 1, 2, 3, 4)], "timber")
        b.add([(-L - .3, s * (W + .35), e - .1), (L + .3, s * (W + .35), e - .1), (L + .3, 0, r + .05), (-L - .3, 0, r + .05)], [(0, 1, 2, 3)], "felt")
    b.box("#3d5a48", 0, W + .03, .15, .95, .06, 2.0)
    for x in (-2.5, 2.2):
        b.box("#f0f0ec", x, W + .02, .85, 1.7, .05, 1.1)
        b.box("window", x, W + .04, .92, 1.56, .05, .96)
    b.box("window", 0, -W - .02, 1.1, 1.5, .05, .8)
    b.box("conc", 0, W + .7, -.5, 2.2, 1.4, .62)
    b.box("timber", 2.6, W + .75, .42, 1.7, .4, .05)
    for x in (1.95, 3.25):
        b.box("#3a3d40", x, W + .75, -.2, .08, .34, .62)
    b.box("#22303c", -2.5, W + .05, 2.02, 2.0, .04, .22)
    text(b, "#f2eee0", "VISITORS SIGN IN", .15, (-2.5, W + .08, 2.13), (1, 0), .01)
    b.make(30)


def strip_sign(name):
    def f(lod):
        b = Part("body")
        w = len(name) * .235 + .6
        for x in (-w / 2 + .2, w / 2 - .2):
            b.box("timber", x, 0, -.6, .12, .12, 2.5)
        b.box("#f2eee0", 0, 0, .95, w, .07, .85)
        for s in (-1, 1):
            r = (-1, 0) if s < 0 else (1, 0)
            text(b, "#24402f", name, .34, (0, s * .045, 1.52), r, 0, 1)
            text(b, "#24402f", "GRASS STRIP. LOOK OUT FOR AIRCRAFT", .12, (0, s * .045, 1.14), r, 0, 1)
        b.make()
    return f


def bowser(lod):
    """A small fuel trailer: tank, hose reel, two wheels and a drawbar."""
    b = Part("body")
    b.box("#3a3d40", 0, 0, .42, 2.9, 1.2, .1)
    b.lathe("#eceae2", (-1.3, 0, 1.08), (1, 0, 0), [(0, .25), (.1, .5), (.25, .58), (2.35, .58), (2.5, .5), (2.6, .25)], 16)
    b.lathe("#c8202a", (-.2, 0, 1.08), (1, 0, 0), [(0, .59), (.35, .59)], 16, False)
    for s in (-1, 1):
        b.lathe("#1a1a1c", (-.1, s * .62, .33), (0, s, 0), [(0, .33), (.2, .33)], 14)
        b.lathe("#c9cdd0", (-.1, s * .82, .33), (0, s, 0), [(0, .15), (.02, .15)], 10)
        b.tube("#3a3d40", (1.4, s * .4, .47), (2.4, 0, .47), .04, 5)
    b.tube("#3a3d40", (2.3, 0, .5), (2.3, 0, -.05), .035, 6)
    b.box("#c8202a", -1.62, 0, .52, .42, .8, .9)
    b.lathe("#1a1a1c", (-1.9, -.12, .95), (0, 1, 0), [(0, .2), (.24, .2)], 12)
    b.make()


def marker(lod):
    """A white ridge tile that marks the strip's edge by day, along z."""
    b = Part("body")
    b.add([(-.22, -.9, -.06), (.22, -.9, -.06), (0, -.9, .17), (-.22, .9, -.06), (.22, .9, -.06), (0, .9, .17)], [(0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2)], "#f4f4f0")
    b.make()

BUILD = {"hangar_a": lambda l: hangar(HANGAR_A, 8.5, 12.2, l, "1", "side", wall="clad_a"),
         "hangar_b": lambda l: hangar(HANGAR_B, 6.5, 11.4, l, "2", "end", wall="clad_a", trim="#3d5a48"),
         "hangar_c": lambda l: hangar([HANGAR_C[0], HANGAR_C[1], HANGAR_C[2], HANGAR_C[3]], 4.7, 7.2, l, "3", "end", 14.0),
         "tower": tower, "club": club, "school": school, "cafe": cafe,
         "stoke_a": lambda l: shed(SHEDS["stoke_a"], l, "clad_a", "#3d5a48"), "stoke_b": lambda l: shed(SHEDS["stoke_b"], l, "clad_b", "#8d9296", 3.6, 4.9),
         "stoke_c": lambda l: shed(SHEDS["stoke_c"], l, "clad_a", "#5f7f94"), "stoke_d": lambda l: shed(SHEDS["stoke_d"], l, "#7d8a78", "#a9a294"),
         "stoke_e": lambda l: shed(SHEDS["stoke_e"], l, "clad_a", "#3d5a48"),
         "farthing_a": lambda l: hangar(FARTHING_A, 4.8, 7.6, l, "1", "end", wall="#7d8a78", trim="#3d5a48"),
         "farthing_b": lambda l: hangar(FARTHING_B, 4.0, 6.0, l, "2", "end", wall="clad_a", trim="#3d5a48")}
SMALL = {"windsock": windsock, "fuel": fuel_point, "fence": fence, "gate": gate, "flood": flood, "light_edge": light("lamp_white"), "light_end": light("lamp_red"),
         "light_start": light("lamp_green"), "hut": hut, "sign_stoke": strip_sign("STOKE AIRFIELD"), "sign_farthing": strip_sign("FARTHING CORNER AIRFIELD"),
         "bowser": bowser, "marker": marker}
for q in ("02", "20", "16", "34", "06", "24", "A", "B"):
    SMALL["board_" + q] = board(q)


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log = a[0] if a else os.path.join(HERE, "air_buildings.log")
    pics = a[1] if len(a) > 1 else ""
    only = a[2] if len(a) > 2 else ""
    out = []
    # where to stand for the picture, relative to the building
    cams = {"hangar_a": ((70, -60, 14), (0, 0, 4)), "hangar_b": ((26, -46, 9), (0, -6, 4)), "hangar_c": ((-30, -12, 4), (0, 0, 2.6)), "tower": ((14, -22, 7), (0, 0, 3)),
            "club": ((5, -15, 3), (0, 0, 1.3)), "school": ((6, -17, 4), (0, 0, 1.3)), "cafe": ((14, -36, 6), (0, 0, 1.5)), "windsock": ((5, -8, 3), (0, 1, 3.8)), "fuel": ((-6, -10, 3), (0, 0, 1.4)),
            "gate": ((-4, -9, 2.2), (0, 0, 1)), "flood": ((4, 12, 3), (0, 0, 5)), "fence": ((2, -6, 2), (0, 0, 1)), "board_20": ((-1, -5, 1.2), (0, 0, .6))}
    try:
        for name, fn in list(BUILD.items()) + list(SMALL.items()):
            if only and name not in only.split(","):
                continue
            for lod in ((0, 1, 2) if name in BUILD else (0,)):
                reset()
                fn(lod)
                out.append(export("ap_" + name + ("" if lod == 0 else "_lod%d" % lod)))
                if pics and name in cams and lod == 0:
                    render(os.path.join(pics, "bl_ap_" + name), [("a", cams[name][0], cams[name][1], 38)], (800, 500), 14)
                open(log, "w").write("\n".join(out) + "\n")
        out.append("DONE")
    except Exception:
        out.append(traceback.format_exc())
        out.append("DONE with an error")
    open(log, "w").write("\n".join(out) + "\n")


main()
