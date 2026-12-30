# Building kit for the Medway Tunnel (Strood side) models of lm_sv_tunnel_west.gd (see tw_build.py).
#
# A building is laid out on its mapped outline in game coordinates (x east, z south, h up from the lowest ground of the
# outline). An Edge is one wall seen from outside: u runs left to right along it, o goes out of the wall, h is up.
# Every building is made twice by the same function: near, and far (FAR) without its fine parts.
# Flat paint colours share one material ("tw_paint", vertex colours), so a building draws in a handful of surfaces.
import bpy, math, os, random

FAR = False
rng = random.Random(11)


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def area(r):
    return sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) / 2


def norm_ring(r):
    """Drop repeats and order the outline so that walking it keeps the inside on the left seen from outside."""
    out = []
    for p in r:
        p = (float(p[0]), float(p[1]))
        if not out or math.dist(p, out[-1]) > 0.05:
            out.append(p)
    if math.dist(out[0], out[-1]) < 0.05:
        out.pop()
    return out if area(out) < 0 else out[::-1]


def offset(r, d):
    """The outline moved out by d metres (in when negative), with mitred corners. r must be a norm_ring."""
    n = len(r)
    out = []
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        l1, l2 = math.dist(a, b), math.dist(b, c)
        d1 = ((b[0] - a[0]) / l1, (b[1] - a[1]) / l1)
        d2 = ((c[0] - b[0]) / l2, (c[1] - b[1]) / l2)
        n1, n2 = (-d1[1], d1[0]), (-d2[1], d2[0])
        m = (n1[0] + n2[0], n1[1] + n2[1])
        k = 1 + n1[0] * n2[0] + n1[1] * n2[1]
        k = max(k, 0.35)
        out.append((b[0] + m[0] / k * d, b[1] + m[1] / k * d))
    return out


class B:
    """One building being made."""

    def __init__(s, name, ring, holes=None):
        s.name = name
        s.ring = norm_ring(ring)
        s.o = (round(sum(p[0] for p in s.ring) / len(s.ring), 1), round(sum(p[1] for p in s.ring) / len(s.ring), 1))
        s.V, s.F, s.M, s.C, s.mats = [], [], [], [], {}
        s.signs = []
        s.top = 0.0
        s.solid = True          # the outline is a wall for collision
        s.boxes = []            # other solid boxes: [x, z, half size, height]

    def face(s, mat, pts):
        col = (1, 1, 1, 1)
        if isinstance(mat, tuple):
            col, mat = lin(mat[1]), mat[0]
        elif mat.startswith("#"):
            col, mat = lin(mat), "tw_paint"
        k = s.mats.setdefault(mat, len(s.mats))
        b = len(s.V)
        for x, h, z in pts:
            s.V.append((x - s.o[0], -(z - s.o[1]), h))
            s.top = max(s.top, h)
        s.F.append(tuple(range(b, b + len(pts))))
        s.M.append(k)
        s.C.append(col)

    def tris(s):
        return sum(len(f) - 2 for f in s.F)

    def edge(s, p, q):
        """The wall between two points, turned so that it is seen from outside the outline."""
        e = Edge(s, p, q)
        m = e.pt(e.L / 2, 0.25, 0)
        if inside((m[0], m[2]), s.ring):
            e = Edge(s, q, p)
        return e

    def edges(s, least=0.0):
        r = s.ring
        out = [Edge(s, r[i], r[(i + 1) % len(r)]) for i in range(len(r))]
        return [e for e in out if e.L >= least]

    def walls(s, mat, h0, h1, ring=None, skip=()):
        r = norm_ring(ring) if ring else s.ring
        for i in range(len(r)):
            e = Edge(s, r[i], r[(i + 1) % len(r)])
            if not any(math.dist(e.mid(), k) < 1.0 for k in skip):
                e.rect(mat, 0, e.L, h0, h1)

    def cap(s, mat, h, ring=None, under=False):
        r = norm_ring(ring) if ring else s.ring
        p = [(x, h, z) for x, z in r]
        s.face(mat, p[::-1] if under else p)

    def slab(s, mat, h0, h1, out=0.0, ring=None, under=True):
        """A flat plate: a roof with an overhang, a parapet band or a canopy."""
        r = offset(norm_ring(ring) if ring else s.ring, out)
        s.walls(mat, h0, h1, r)
        s.cap(mat, h1, r)
        if under and out > 0.1:
            s.cap(mat, h0, r, True)

    def hip(s, mat, h, rise, run, over=0.6, ring=None, soffit="#d9d6cc", fascia="#3b3a38", top=None):
        """A roof rising inwards from the eaves by `rise` over `run` metres, flat beyond that."""
        r = norm_ring(ring) if ring else s.ring
        lo, hi = offset(r, over), offset(r, -run)
        n = len(r)
        dz = over * rise / run
        for i in range(n):
            j = (i + 1) % n
            s.face(mat, [(lo[i][0], h, lo[i][1]), (lo[j][0], h, lo[j][1]), (hi[j][0], h + rise + dz, hi[j][1]), (hi[i][0], h + rise + dz, hi[i][1])])
        s.cap(top or mat, h + rise + dz, hi)
        s.walls(fascia, h - 0.22, h, lo)
        s.cap(soffit, h - 0.22, lo, True)

    def gable(s, mat, wall, quad, h, rise, over=0.4, side=0.3, trim=None):
        """A double pitch over four corners, the ridge from the middle of side 0-1 to the middle of side 2-3."""
        a, b, c, d = quad
        m0, m1 = mid(a, b), mid(c, d)
        half = math.dist(a, b) / 2
        dz = over * rise / half

        def out(p, q, k):
            L = math.dist(p, q)
            return (p[0] + (p[0] - q[0]) / L * k, p[1] + (p[1] - q[1]) / L * k)
        A, D = out(out(a, b, over), d, side), out(out(d, c, over), a, side)
        Bq, Cq = out(out(b, a, over), c, side), out(out(c, d, over), b, side)
        M0, M1 = out(m0, m1, side), out(m1, m0, side)
        up = [(A, D, M1, M0), (Cq, Bq, M0, M1)]
        for p0, p1, r1, r0 in up:
            f = [(p0[0], h - dz, p0[1]), (p1[0], h - dz, p1[1]), (r1[0], h + rise, r1[1]), (r0[0], h + rise, r0[1])]
            if _up(f) < 0:
                f = f[::-1]
            s.face(mat, f)
            s.face(trim or "#55524c", [(x, y - 0.12, z) for x, y, z in f[::-1]])
        for p, q, m in ((a, b, m0), (c, d, m1)):
            f = [(p[0], h, p[1]), (q[0], h, q[1]), (m[0], h + rise - 0.05, m[1])]
            other = m1 if m is m0 else m0
            if _facing(f, (m[0] - other[0], m[1] - other[1])) < 0:
                f = f[::-1]
            s.face(wall, f)

    def bar(s, mat, p, q, w, h=None, always=False):
        """A straight member between two points (x, h, z), four-sided without ends."""
        if FAR and not always:
            return
        h = h or w
        d = [q[i] - p[i] for i in range(3)]
        L = math.sqrt(sum(c * c for c in d)) or 1e-6
        d = [c / L for c in d]
        u = [0.0, 1.0, 0.0] if abs(d[1]) < 0.9 else [1.0, 0.0, 0.0]
        k = sum(u[i] * d[i] for i in range(3))
        u = [u[i] - k * d[i] for i in range(3)]
        n = math.sqrt(sum(c * c for c in u))
        u = [c / n for c in u]
        v = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
        e = [[tuple(x[i] + u[i] * a * h / 2 + v[i] * b * w / 2 for i in range(3)) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))] for x in (p, q)]
        for i in range(4):
            j = (i + 1) % 4
            f = [e[0][i], e[0][j], e[1][j], e[1][i]]
            c = [sum(x[t] for x in f) / 4 - (p[t] + q[t]) / 2 for t in range(3)]
            if sum(_n(f)[t] * c[t] for t in range(3)) < 0:
                f = f[::-1]
            s.face(mat, f)

    def drum(s, mat, x, z, h0, h1, r0, r1=None, n=12, cap=True, skip=0):
        r1 = r0 if r1 is None else r1
        a = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n)]
        for i in range(n):
            if skip and i % skip:
                continue
            c, d = a[i], a[(i + 1) % n]
            f = [(x + d[0] * r0, h0, z + d[1] * r0), (x + c[0] * r0, h0, z + c[1] * r0)]
            f += [(x + c[0] * r1, h1, z + c[1] * r1), (x + d[0] * r1, h1, z + d[1] * r1)] if r1 > 0.01 else [(x, h1, z)]
            s.face(mat, f)
        if cap and r1 > 0.01:
            s.face(mat, [(x + c[0] * r1, h1, z + c[1] * r1) for c in a[::-1]])

    def dome(s, mat, x, z, h, r, rise, n=12, rings=3):
        for i in range(rings):
            a, b = math.pi / 2 * i / rings, math.pi / 2 * (i + 1) / rings
            s.drum(mat, x, z, h + rise * math.sin(a), h + rise * math.sin(b), r * math.cos(a), r * math.cos(b), n, cap=False)

    def cupola(s, x, z, h, w=2.0, body=1.7, white="#e6e5df", roof="#4a4c50", ax=(1, 0)):
        """A square louvred turret with a small pyramid roof."""
        az = (-ax[1], ax[0])
        P = lambda a, b: (x + ax[0] * a + az[0] * b, z + ax[1] * a + az[1] * b)
        q = lambda k: [P(-k, -k), P(k, -k), P(k, k), P(-k, k)]
        s.walls(white, h, h + body, q(w / 2))
        s.slab(white, h + body, h + body + 0.15, 0.2, q(w / 2))
        s.hip(roof, h + body + 0.15, w * 0.45, w * 0.48, 0.12, q(w / 2), white, white)
        if not FAR:
            r = norm_ring(q(w / 2))
            for i in range(4):
                e = Edge(s, r[i], r[(i + 1) % 4])
                for k in range(4):
                    e.rect("#8a8d8c", 0.3, e.L - 0.3, h + 0.35 + k * 0.3, h + 0.48 + k * 0.3, 0.03)

    def sign(s, e, text, u, h, size, ink, widest=0.0, out=0.12, up=False):
        if FAR:
            return
        p = e.pt(u, out, h)
        s.signs.append([text, round(p[0], 2), round(h, 2), round(p[2], 2), round(e.n[0], 4), round(e.n[1], 4), size, ink, round(widest, 2), 1 if up else 0])


def mid(a, b, t=0.5):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def inside(p, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


def _n(f):
    """Normal of a face given as (x, h, z) points, in the same axes, for the winding the exporter keeps."""
    a, b, c = f[0], f[1], f[2]
    u = [b[i] - a[i] for i in range(3)]
    v = [c[i] - a[i] for i in range(3)]
    return [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]


def _up(f):
    return _n(f)[1]


def _facing(f, d):
    n = _n(f)
    return n[0] * d[0] + n[2] * d[1]


class Edge:
    def __init__(s, b, p, q):
        s.b, s.p, s.q = b, p, q
        s.L = math.dist(p, q)
        s.d = ((q[0] - p[0]) / s.L, (q[1] - p[1]) / s.L)
        s.n = (-s.d[1], s.d[0])

    def mid(s):
        return mid(s.p, s.q)

    def pt(s, u, o, h):
        return (s.p[0] + s.d[0] * u + s.n[0] * o, h, s.p[1] + s.d[1] * u + s.n[1] * o)

    def f(s, mat, pts):
        s.b.face(mat, [s.pt(*p) for p in pts])

    def rect(s, mat, u0, u1, h0, h1, o=0.0):
        if u1 > u0 and h1 > h0:
            s.f(mat, [(u0, o, h0), (u1, o, h0), (u1, o, h1), (u0, o, h1)])

    def poly(s, mat, pts, o=0.0):
        """An upright outline of (u, h) points, anticlockwise seen from outside."""
        s.f(mat, [(u, o, h) for u, h in pts])

    def box(s, mat, u0, u1, h0, h1, o1, o0=0.0, faces="FLRTB", always=False):
        if u1 <= u0 or h1 <= h0 or (FAR and not always):
            return
        if "F" in faces:
            s.rect(mat, u0, u1, h0, h1, o1)
        if "L" in faces:
            s.f(mat, [(u0, o0, h0), (u0, o1, h0), (u0, o1, h1), (u0, o0, h1)])
        if "R" in faces:
            s.f(mat, [(u1, o1, h0), (u1, o0, h0), (u1, o0, h1), (u1, o1, h1)])
        if "T" in faces:
            s.f(mat, [(u0, o1, h1), (u1, o1, h1), (u1, o0, h1), (u0, o0, h1)])
        if "B" in faces:
            s.f(mat, [(u0, o0, h0), (u1, o0, h0), (u1, o1, h0), (u0, o1, h0)])

    def glass(s, u0, u1, h0, h1, o=0.05, tint="tw_glass", lit=0.35):
        g = rng.choice(["#ffb060", "#ffc484", "#e8c090"]) if rng.random() < lit else "#000000"
        s.rect((tint, g), u0, u1, h0, h1, o)

    def arch(s, mat, cx, h, r, n=8, o=0.0, base=0.0, flat=1.0):
        """A half-round plate standing on h - base."""
        p = [(cx + r * math.cos(math.pi * i / n), h + r * flat * math.sin(math.pi * i / n)) for i in range(n + 1)]
        if base:
            p = [(cx - r, h - base), (cx + r, h - base)] + p[1:-1] if False else [(cx + r, h)] + p[1:-1] + [(cx - r, h), (cx - r, h - base), (cx + r, h - base)]
        s.poly(mat, p, o)

    def win(s, u, h, w, t, col="#eceae3", bars=(1, 1), sill=None, head=None, lit=0.35, frame=0.08, tint="tw_glass"):
        """A window centred at u, its foot at h: frame, glass, thin bars, and a stone sill or head if given."""
        if FAR:
            s.glass(u - w / 2, u + w / 2, h, h + t, 0.04, tint, lit)
            return
        s.rect(col, u - w / 2, u + w / 2, h, h + t, 0.035)
        s.glass(u - w / 2 + frame, u + w / 2 - frame, h + frame, h + t - frame, 0.05, tint, lit)
        for i in range(1, bars[0] + 1):
            x = u - w / 2 + w * i / (bars[0] + 1)
            s.rect(col, x - 0.03, x + 0.03, h + frame, h + t - frame, 0.065)
        for i in range(1, bars[1] + 1):
            y = h + t * i / (bars[1] + 1)
            s.rect(col, u - w / 2 + frame, u + w / 2 - frame, y - 0.03, y + 0.03, 0.065)
        if sill:
            s.box(sill, u - w / 2 - 0.1, u + w / 2 + 0.1, h - 0.14, h, 0.13, 0.0, "FT")
        if head:
            s.rect(head, u - w / 2 - 0.12, u + w / 2 + 0.12, h + t, h + t + 0.24, 0.04)

    def round_win(s, u, h, w, t, col="#eceae3", ring=None, lit=0.35):
        """A round-headed window: t is the height to the springing."""
        r = w / 2
        if ring and not FAR:
            s.arch(ring, u, h + t, r + 0.24, 8, 0.03)
        if not FAR:
            s.arch(col, u, h + t, r, 8, 0.045, t)
        g = "#ffb060" if rng.random() < lit else "#000000"
        s.arch(("tw_glass", g), u, h + t, r - 0.09, 6, 0.06, t - 0.09)
        if not FAR:
            s.rect(col, u - r, u + r, h + t - 0.03, h + t + 0.05, 0.075)
            s.rect(col, u - r, u + r, h + t * 0.5 - 0.03, h + t * 0.5 + 0.03, 0.075)
            s.rect(col, u - 0.03, u + 0.03, h, h + t + r - 0.1, 0.075)

    def bays(s, n, m=0.0, m1=None):
        """Middles of n equal bays, leaving m metres at each end."""
        m1 = m if m1 is None else m1
        w = (s.L - m - m1) / n
        return [m + w * (i + 0.5) for i in range(n)]

    def band(s, mat, h0, h1, o=0.06, always=True):
        s.box(mat, -o * 0.0, s.L, h0, h1, o, 0.0, "FTB", always)

    def balcony(s, u, h, w, d=1.5, col="#2f3336", rail=1.1, bars=9, slab="#33373a"):
        if FAR:
            s.box(slab, u - w / 2, u + w / 2, h - 0.2, h + 0.5, d, 0.0, "FLRB", True)
            return
        s.box(slab, u - w / 2, u + w / 2, h - 0.2, h, d, 0.0, "FLRTB")
        a, c = u - w / 2, u + w / 2
        for hh in (h + 0.1, h + rail):
            s.box(col, a, c, hh - 0.05, hh, d, d - 0.04, "FT")
            s.f(col, [(a, 0, hh - 0.05), (a, d, hh - 0.05), (a, d, hh), (a, 0, hh)])
            s.f(col, [(c, d, hh - 0.05), (c, 0, hh - 0.05), (c, 0, hh), (c, d, hh)])
        for i in range(bars + 1):
            x = a + (c - a - 0.05) * i / bars
            s.rect(col, x, x + 0.05, h, h + rail, d)
        for y in (d * 0.33, d * 0.66):
            s.f(col, [(a, y, h), (a, y + 0.05, h), (a, y + 0.05, h + rail), (a, y, h + rail)])
            s.f(col, [(c, y + 0.05, h), (c, y, h), (c, y, h + rail), (c, y + 0.05, h + rail)])


def export(path, builds):
    """One file with a near and a far object for each building."""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for b, name in builds:
        me = bpy.data.meshes.new(name)
        me.from_pydata(b.V, [], b.F)
        for k in b.mats:
            me.materials.append(bpy.data.materials.get(k) or bpy.data.materials.new(k))
        ca = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        i = 0
        for p, mi, c in zip(me.polygons, b.M, b.C):
            p.material_index = mi
            for _ in range(p.loop_total):
                ca.data[i].color = c
                i += 1
        me.color_attributes.active_color = ca
        me.color_attributes.render_color_index = 0
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_apply=False, export_materials="EXPORT",
                              export_image_format="NONE", export_vertex_color="ACTIVE", export_texcoords=False)
