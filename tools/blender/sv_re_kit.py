# Street-front builder for the Rochester High Street models of lm_sv_roch_east.gd (see sv_roch_east.py).
# A copy of rc_kit.py (the George Lane to College Yard part) with its own material names and a few more parts.
#
# Every building is laid out on its mapped outline. A Frame is one wall seen from outside: x runs left to
# right along it, y goes into the building (0 = the wall face, negative = out over the pavement), z is up from
# the pavement. Walls have real window openings with reveals, and shop windows a shallow lit display behind
# clear glass. All flat paint colours share one material ("se_paint", vertex colours), so a whole group of
# buildings draws in about a dozen surfaces.
#
# FAR = True builds the same thing without its fine parts, for the distant version.
import bpy, bmesh, math, os, random

FAR = False
REAR = None               # the way into the building from its street front: walls facing that way get plain back windows
O = (0.0, 0.0)             # group origin, game x, z
_V, _F, _M, _C = [], [], [], []
_mats = {}
SIGNS = []                 # lettering for the game: [text, x, y, z, facing x, facing z, letter height, colour, max width]
LAMPS = []                 # lantern positions, for the night lights
COUNT = []                 # [building, triangles]
rng = random.Random(7)


def reset(origin):
    global O
    O = origin
    for a in (_V, _F, _M, _C, SIGNS, LAMPS, COUNT):
        a.clear()
    _mats.clear()
    rng.seed(7)


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def tris():
    return sum(len(f) - 2 for f in _F)


def face(mat, pts):
    """pts: Blender coordinates, anticlockwise seen from outside. mat: a key, "#rrggbb" paint, or
    ("se_glass" / "se_inside", "#rrggbb") for a surface that uses its vertex colour."""
    col = (1, 1, 1, 1)
    if isinstance(mat, tuple):
        col = lin(mat[1])
        mat = mat[0]
    elif mat.startswith("#"):
        col = lin(mat)
        mat = "se_paint"
    if mat not in _mats:
        _mats[mat] = len(_mats)
    b = len(_V)
    _V.extend(pts)
    _F.append(tuple(range(b, b + len(pts))))
    _M.append(_mats[mat])
    _C.append(col)


def wpt(gx, gz, h):
    return (gx - O[0], -(gz - O[1]), h)


class Op:
    """An opening: x0..x1, z0 up to z1 (the springing if arched). arch: "", "round", "seg", "point" or "soft"
    (a flat top with rounded corners of radius `rise`)."""

    def __init__(s, cx, w, z0, h, arch="", rise=0.0):
        s.x0, s.x1, s.z0, s.z1, s.arch = cx - w / 2, cx + w / 2, z0, z0 + h, arch
        s.cx, s.w, s.h = cx, w, h
        s.rise = {"": 0.0, "round": w / 2, "seg": rise or w * 0.15, "point": rise or w * 0.6, "soft": rise or 0.4}[arch]
        s.top = s.z1 + s.rise

    def curve(s, grow=0.0, n=None):
        """Arch points from the right springing over to the left one, `grow` metres larger."""
        if not s.arch:
            return []
        n = n or (12 if s.arch != "seg" else 8)
        a, r = s.w / 2, s.rise
        pts = []
        if s.arch == "soft":
            for cx, t0 in ((s.x1 - r, 0.0), (s.x0 + r, math.pi / 2)):
                pts += [(cx + (r + grow) * math.cos(t0 + math.pi / 2 * i / 4), s.z1 + (r + grow) * math.sin(t0 + math.pi / 2 * i / 4)) for i in range(5)]
            return pts
        if s.arch == "point":
            # two arcs, each centred on the springing line beyond the middle
            R = (a * a + r * r) / (2 * a)
            c = R - a
            top = math.atan2(r, c)
            half = n // 2
            for i in range(half + 1):
                t = top * i / half
                pts.append((s.cx - c + (R + grow) * math.cos(t), s.z1 + (R + grow) * math.sin(t)))
            m = [(2 * s.cx - x, z) for x, z in pts[:-1]]
            pts[-1] = (s.cx, pts[-1][1])
            return pts + m[::-1]
        R = (a * a + r * r) / (2 * r)
        zc = s.z1 + r - R
        t0 = math.asin(min(1.0, a / R)) if r < a else math.pi / 2
        for i in range(n + 1):
            t = -t0 + 2 * t0 * i / n
            pts.append((s.cx - (R + grow) * math.sin(t), zc + (R + grow) * math.cos(t)))
        return pts


class Frame:
    def __init__(s, p, q, inside, y0):
        ax = (q[0] - p[0], -(q[1] - p[1]))
        dn = (-ax[1], ax[0])
        ii = (inside[0] - p[0], -(inside[1] - p[1]))
        if dn[0] * ii[0] + dn[1] * ii[1] < 0:
            p, q = q, p
            ax = (-ax[0], -ax[1])
            dn = (-ax[1], ax[0])
        L = math.hypot(*ax)
        s.W, s.p, s.y0 = L, p, y0
        s.ax, s.dn = (ax[0] / L, ax[1] / L), (dn[0] / L, dn[1] / L)
        s.o = (p[0] - O[0], -(p[1] - O[1]))
        global REAR
        if REAR is None:
            REAR = s.dn

    def at(s, x, y, z):
        return (s.o[0] + s.ax[0] * x + s.dn[0] * y, s.o[1] + s.ax[1] * x + s.dn[1] * y, s.y0 + z)

    def loc(s, g):
        d = (g[0] - O[0] - s.o[0], -(g[1] - O[1]) - s.o[1])
        return (d[0] * s.ax[0] + d[1] * s.ax[1], d[0] * s.dn[0] + d[1] * s.dn[1])

    def game(s, x, y, z):
        b = s.at(x, y, z)
        return (b[0] + O[0], b[2], -b[1] + O[1])

    def f(s, mat, pts):
        face(mat, [s.at(*p) for p in pts])

    def rect(s, mat, x0, x1, z0, z1, y=0.0):
        s.f(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)])

    def box(s, mat, x0, x1, z0, z1, out, inn=0.0, faces="FLRTB", always=False):
        """From y = -out (front) back to y = inn."""
        if x1 - x0 <= 0 or z1 - z0 <= 0:
            return
        if FAR and not always and (min(x1 - x0, z1 - z0) < 0.3 or (x1 - x0) * (z1 - z0) < 0.5):
            return
        a, b = -out, inn
        if "F" in faces:
            s.f(mat, [(x0, a, z0), (x1, a, z0), (x1, a, z1), (x0, a, z1)])
        if "K" in faces:
            s.f(mat, [(x1, b, z0), (x0, b, z0), (x0, b, z1), (x1, b, z1)])
        if "L" in faces:
            s.f(mat, [(x0, b, z0), (x0, a, z0), (x0, a, z1), (x0, b, z1)])
        if "R" in faces:
            s.f(mat, [(x1, a, z0), (x1, b, z0), (x1, b, z1), (x1, a, z1)])
        if "T" in faces:
            s.f(mat, [(x0, a, z1), (x1, a, z1), (x1, b, z1), (x0, b, z1)])
        if "B" in faces and z0 > 1.5:
            s.f(mat, [(x0, b, z0), (x1, b, z0), (x1, a, z0), (x0, a, z0)])

    def beam(s, mat, p, q, w, h=None, always=False):
        """A straight bar between two points of the frame."""
        if FAR and not always:
            return
        h = w if h is None else h
        d = [q[i] - p[i] for i in range(3)]
        L = math.sqrt(sum(c * c for c in d)) or 1e-6
        d = [c / L for c in d]
        # side vector: as near the wall normal as possible
        u = [0.0, 1.0, 0.0] if abs(d[1]) < 0.9 else [1.0, 0.0, 0.0]
        dot = sum(u[i] * d[i] for i in range(3))
        u = [u[i] - dot * d[i] for i in range(3)]
        n = math.sqrt(sum(c * c for c in u))
        u = [c / n for c in u]
        v = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
        c = []
        for e in (p, q):
            c.append([tuple(e[i] + u[i] * a * h / 2 + v[i] * b * w / 2 for i in range(3)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        for i in range(4):
            j = (i + 1) % 4
            s.f(mat, [c[0][i], c[0][j], c[1][j], c[1][i]])
        s.f(mat, c[0][::-1])
        s.f(mat, c[1])

    def cyl(s, mat, x, y, z0, z1, r0, r1=None, n=8, cap=True, always=False, turn=0.0):
        if FAR and not always:
            return
        r1 = r0 if r1 is None else r1
        a = [(math.cos(turn + 2 * math.pi * i / n), math.sin(turn + 2 * math.pi * i / n)) for i in range(n)]
        for i in range(n):
            c, d = a[i], a[(i + 1) % n]
            pts = [(x + c[0] * r0, y + c[1] * r0, z0), (x + d[0] * r0, y + d[1] * r0, z0)]
            pts += [(x + d[0] * r1, y + d[1] * r1, z1), (x + c[0] * r1, y + c[1] * r1, z1)] if r1 > 0.001 else [(x, y, z1)]
            s.f(mat, pts)
        if cap and r1 > 0.001:
            s.f(mat, [(x + c[0] * r1, y + c[1] * r1, z1) for c in a])

    def disc(s, mat, cx, cz, rx, rz, out, n=16, thick=0.04):
        """An upright oval plate on the wall."""
        if FAR:
            return
        p = [(cx + rx * math.cos(2 * math.pi * i / n), cz + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]
        s.f(mat, [(x, -out, z) for x, z in p])
        for i in range(n):
            a, b = p[i], p[(i + 1) % n]
            s.f(mat, [(b[0], -out, b[1]), (a[0], -out, a[1]), (a[0], -out + thick, a[1]), (b[0], -out + thick, b[1])])

    # ------------------------------------------------------------------ walls and openings

    def wall(s, mat, x0, x1, z0, z1, ops=(), y=0.0, t=0.16, reveal=None):
        """A wall face with openings cut in it, reveals `t` deep. In the far version the openings are dark plates."""
        if FAR:
            s.rect(mat, x0, x1, z0, z1, y)
            for o in ops:
                s.f(("se_glass", "#000000"), [(o.x0, y - 0.03, o.z0), (o.x1, y - 0.03, o.z0), (o.x1, y - 0.03, o.z1 + o.rise * 0.7), (o.x0, y - 0.03, o.z1 + o.rise * 0.7)])
            return
        reveal = reveal or mat
        zs = sorted({z0, z1, *[min(max(v, z0), z1) for o in ops for v in (o.z0, o.z1, o.top)]})
        for a, b in zip(zs, zs[1:]):
            if b - a < 1e-5:
                continue
            m = (a + b) / 2
            cut = sorted([(o.x0, o.x1) for o in ops if o.z0 < m < o.top])
            x = x0
            for c in cut + [(x1, x1)]:
                if c[0] - x > 1e-4:
                    s.rect(mat, x, c[0], a, b, y)
                x = max(x, c[1])
        for o in ops:
            y1 = y + t
            s.f(reveal, [(o.x0, y, o.z0), (o.x0, y1, o.z0), (o.x0, y1, o.z1), (o.x0, y, o.z1)])
            s.f(reveal, [(o.x1, y1, o.z0), (o.x1, y, o.z0), (o.x1, y, o.z1), (o.x1, y1, o.z1)])
            s.f(reveal, [(o.x0, y, o.z0), (o.x1, y, o.z0), (o.x1, y1, o.z0), (o.x0, y1, o.z0)])
            if not o.arch:
                s.f(reveal, [(o.x0, y1, o.z1), (o.x1, y1, o.z1), (o.x1, y, o.z1), (o.x0, y, o.z1)])
                continue
            c = o.curve()
            for p, q in zip(c, c[1:]):
                s.f(reveal, [(p[0], y, p[1]), (q[0], y, q[1]), (q[0], y1, q[1]), (p[0], y1, p[1])])
                if o.top - min(p[1], q[1]) > 1e-4:
                    s.f(mat, [(q[0], y, q[1]), (p[0], y, p[1]), (p[0], y, o.top), (q[0], y, o.top)] if o.top - p[1] > 1e-4 and o.top - q[1] > 1e-4
                        else ([(q[0], y, q[1]), (p[0], y, p[1]), (p[0], y, o.top)] if o.top - p[1] > 1e-4 else [(q[0], y, q[1]), (p[0], y, p[1]), (q[0], y, o.top)]))

    def pane(s, mat, o, y):
        s.f(mat, [(o.x0, y, o.z0), (o.x1, y, o.z0), (o.x1, y, o.z1)] + [(x, y, z) for x, z in o.curve()[1:-1]] + [(o.x0, y, o.z1)])

    def frame(s, o, col, y, t=0.07, d=0.06):
        """The frame round an opening, following its arch."""
        s.box(col, o.x0, o.x0 + t, o.z0, o.z1, d - y, y, "FR")
        s.box(col, o.x1 - t, o.x1, o.z0, o.z1, d - y, y, "FL")
        s.box(col, o.x0, o.x1, o.z0, o.z0 + t, d - y, y, "FT")
        if not o.arch:
            s.box(col, o.x0, o.x1, o.z1 - t, o.z1, d - y, y, "FB")
        elif not FAR:
            a, b = o.curve(), o.curve(-t)
            for i in range(len(a) - 1):
                s.f(col, [(a[i][0], y - d, a[i][1]), (a[i + 1][0], y - d, a[i + 1][1]), (b[i + 1][0], y - d, b[i + 1][1]), (b[i][0], y - d, b[i][1])])

    def bars(s, o, col, y, nx, nz, w=0.035, out=0.035):
        """Glazing bars as thin plates in front of the glass."""
        if FAR:
            return
        for i in range(1, nx + 1):
            x = o.x0 + o.w * i / (nx + 1)
            top = o.z1
            if o.arch:
                c = o.curve()
                for p, q in zip(c, c[1:]):
                    if q[0] <= x <= p[0]:
                        top = q[1] + (p[1] - q[1]) * ((x - q[0]) / max(1e-6, p[0] - q[0]))
            s.rect(col, x - w / 2, x + w / 2, o.z0, top, y - out)
        for i in range(1, nz + 1):
            z = o.z0 + (o.z1 - o.z0) * i / (nz + (0 if o.arch else 1))
            s.rect(col, o.x0, o.x1, z - w / 2, z + w / 2, y - out)

    def sash(s, o, col="#ecebe4", nx=1, nz=3, sill="#dedbd0", y=0.0, t=0.16, head=None, lit=None):
        """A sash window in opening `o`: glass, white frame, thin bars, a thicker meeting rail, sill and blind."""
        if FAR:
            return
        if lit is None:
            lit = rng.random() < 0.4
        g = "#000000" if not lit else rng.choice(["#ffb060", "#ffc484", "#e8a050"])
        s.pane(("se_glass", g), o, y + t)
        k = rng.random()
        if k < 0.45:      # a blind or curtains part drawn, seen through the glass
            h = (o.z1 - o.z0) * rng.uniform(0.18, 0.5)
            if k < 0.2:
                s.rect(("se_inside", "#c9c0ab") if lit else "#8f8d84", o.x0, o.x1, o.z1 - h, o.z1, y + t - 0.012)
            else:
                c = o.w * 0.2
                s.rect(("se_inside", "#b8ab94") if lit else "#7f7d76", o.x0, o.x0 + c, o.z0, o.z1, y + t - 0.012)
                s.rect(("se_inside", "#b8ab94") if lit else "#7f7d76", o.x1 - c, o.x1, o.z0, o.z1, y + t - 0.012)
        s.frame(o, col, y + t)
        s.bars(o, col, y + t, nx, nz)
        if nz >= 1:
            zm = o.z0 + (o.z1 - o.z0) * 0.5
            s.box(col, o.x0, o.x1, zm - 0.03, zm + 0.03, 0.07 - (y + t), y + t, "FTB")
        if sill:
            s.box(sill, o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.09 - y, y)
        if head:
            s.box(head, o.x0 - 0.12, o.x1 + 0.12, o.z1, o.z1 + 0.26, 0.03 - y, y)

    def arch_band(s, mat, o, w, out, y=0.0, foot=True):
        """A moulded band round an arched opening."""
        if FAR:
            return
        a, b = o.curve(), o.curve(w)
        if foot:
            a = [(o.x1, o.z0)] + a + [(o.x0, o.z0)]
            b = [(o.x1 + w, o.z0)] + b + [(o.x0 - w, o.z0)]
        f = y - out
        for i in range(len(a) - 1):
            s.f(mat, [(a[i][0], f, a[i][1]), (b[i][0], f, b[i][1]), (b[i + 1][0], f, b[i + 1][1]), (a[i + 1][0], f, a[i + 1][1])])
            s.f(mat, [(b[i][0], f, b[i][1]), (b[i][0], y, b[i][1]), (b[i + 1][0], y, b[i + 1][1]), (b[i + 1][0], f, b[i + 1][1])])

    # ------------------------------------------------------------------ shops

    def display(s, o, y, back="#5a5148", goods=None, deep=0.75):
        """A shop window: a shallow lit space with goods in it behind clear glass."""
        if FAR:
            return
        goods = goods or ["#a84a3c", "#d8c48a", "#5a7f8c", "#e6e0d2", "#6f8a52", "#c98a3a"]
        a, b, x0, x1, z0, z1 = y + 0.02, y + deep, o.x0, o.x1, o.z0, o.top
        I = lambda c: ("se_inside", c)
        s.f(I(back), [(x0, b, z0), (x1, b, z0), (x1, b, z1), (x0, b, z1)])
        s.f(I("#8a8174"), [(x0, a, z0 + 0.01), (x1, a, z0 + 0.01), (x1, b, z0 + 0.01), (x0, b, z0 + 0.01)])
        s.f(I("#d8d2c4"), [(x0, b, z1), (x1, b, z1), (x1, a, z1), (x0, a, z1)])
        s.f(I(back), [(x0, a, z0), (x0, b, z0), (x0, b, z1), (x0, a, z1)])
        s.f(I(back), [(x1, b, z0), (x1, a, z0), (x1, a, z1), (x1, b, z1)])
        H = z1 - z0
        for lvl in (0.0, 0.42):
            if lvl:
                s.box(I("#b9ab92"), x0, x1, z0 + H * lvl - 0.03, z0 + H * lvl, -(b - 0.3), b, "FTB")
            x = x0 + 0.12
            while x < x1 - 0.2:
                w = rng.uniform(0.14, 0.34)
                h = min(rng.uniform(0.18, 0.55), H * 0.34)
                if rng.random() < 0.8:
                    yy = rng.uniform(a + 0.15, b - 0.35) if not lvl else b - 0.25
                    s.box(I(rng.choice(goods)), x, min(x + w, x1 - 0.05), z0 + H * lvl + 0.01, z0 + H * lvl + h, -yy, yy + 0.2, "FLRT")
                x += w + rng.uniform(0.08, 0.3)
        s.pane("se_clear", o, y)

    def door(s, o, col, y, glazed=0.0, handle="#b8944e", panel=None, leaves=1, light=0.0):
        """A panelled door filling the opening; `glazed` 0..1 is the glazed upper part, `light` a fanlight's height."""
        if FAR:
            return
        zt = o.z1 - light
        s.rect(col, o.x0, o.x1, o.z0, zt, y)
        if light or o.arch:
            g = Op(o.cx, o.w, zt, light, o.arch, o.rise) if o.arch else Op(o.cx, o.w, zt, light)
            s.pane(("se_glass", "#ffb060"), g, y)
            s.box(col, o.x0, o.x1, zt - 0.04, zt + 0.05, 0.05 - y, y, "FTB")
        lw = o.w / leaves
        panel = panel or col
        for k in range(leaves):
            a, b = o.x0 + lw * k + 0.1, o.x0 + lw * (k + 1) - 0.1
            H = zt - o.z0
            if glazed:
                zg = o.z0 + H * (1 - glazed)
                s.rect(("se_glass", "#ffb060"), a, b, zg, zt - 0.14, y - 0.012)
                rows = [(o.z0 + 0.2, zg - 0.14)]
            else:
                rows = [(o.z0 + 0.2, o.z0 + H * 0.4), (o.z0 + H * 0.47, zt - 0.16)]
            for r0, r1 in rows:
                if leaves == 1 and b - a > 0.6:
                    m = (a + b) / 2
                    s.box(panel, a, m - 0.05, r0, r1, 0.03 - y, y, "FLRT")
                    s.box(panel, m + 0.05, b, r0, r1, 0.03 - y, y, "FLRT")
                else:
                    s.box(panel, a, b, r0, r1, 0.03 - y, y, "FLRT")
            hx = b - 0.02 if k == 0 else a + 0.02
            s.box(handle, hx - 0.03, hx + 0.03, o.z0 + 1.0, o.z0 + 1.12, 0.06 - y, y, "FLRT")

    def shopfront(s, x0, x1, top, col, fascia, parts, text="", ink="#e8d9a8", riser=0.55, fh=0.5, size=0.26,
                  back="#5a5148", trim=None, cornice=None, goods=None, lights=2, mull=None, base=-0.6, y=0.0, recess=0.0, dcol=None):
        """A timber shopfront from x0 to x1, `top` metres to the top of its cornice. parts: list of ("w", width) windows and
        ("d", width) doors from left to right; widths are shared out over the frontage."""
        cornice = cornice or col
        trim = trim or col
        dcol = dcol or col
        ct = 0.16
        zf = top - ct - fh                          # underside of the fascia
        pw = 0.24
        n = len(parts)
        room = (x1 - x0) - pw * (n + 1)
        tot = float(sum(p[1] for p in parts))
        x = x0 + pw
        ops = []
        grid = [p[2] if len(p) > 2 else None for p in parts]
        for kind, w in [p[:2] for p in parts]:
            w = w / tot * room
            if kind == "w":
                ops.append(("w", Op(x + w / 2, w, riser, zf - 0.08 - riser)))
            elif kind == "d":
                ops.append(("d", Op(x + w / 2, w, 0.02, zf - 0.08 - 0.02)))
            else:
                ops.append(("p", Op(x + w / 2, w, riser, 1.0)))
            x += w + pw
        s.wall(col, x0, x1, base, top - ct, [o for k, o in ops if k != "p"], y=y, t=0.1)
        for (k, o), gr in zip(ops, grid):
            if k == "w":
                s.display(o, y + 0.1, back, goods)
                s.frame(o, trim, y + 0.1, 0.06, 0.05)
                m = mull if mull is not None else max(0, int(round(o.w / 0.95)) - 1)
                if gr:
                    s.bars(o, trim, y + 0.1, gr[0], gr[1], 0.045, 0.045)
                else:
                    s.bars(o, trim, y + 0.1, m, 0, 0.055, 0.045)
                if lights and not gr:
                    zt = o.z0 + (o.z1 - o.z0) * 0.76
                    s.rect(trim, o.x0, o.x1, zt - 0.03, zt + 0.03, y + 0.05)
                s.box(trim, o.x0 - 0.05, o.x1 + 0.05, o.z0 - 0.07, o.z0, 0.07 - y, y, "FLRT")
                s.box(trim, o.x0 + 0.08, o.x1 - 0.08, 0.14, riser - 0.14, 0.025 - y, y, "FLRT")
            elif k == "d":
                s.door(o, dcol, y + 0.1, glazed=0.62, light=max(0.0, (o.z1 - o.z0) - 2.15))
                s.box("#b7b2a4", o.x0 - 0.05, o.x1 + 0.05, -0.3, 0.02, 0.12 - y, y + 0.1, "FLRT")
        # pilasters at the ends and between the parts, with small caps
        xs = [x0] + [o.x1 for k, o in ops]
        for a in xs:
            s.box(trim, a + 0.02, a + pw - 0.02, base, zf, 0.07 - y, y, "FLR")
            s.box(trim, a - 0.01 if a > x0 else a, a + pw + 0.01, zf - 0.2, zf, 0.12 - y, y)
        s.box(fascia, x0, x1, zf, top - ct, 0.12 - y, y, always=True)
        s.box(cornice, x0 - 0.02, x1 + 0.02, top - ct, top, 0.3 - y, y, always=True)
        s.box(cornice, x0, x1, top - ct - 0.07, top - ct, 0.2 - y, y, "FLRB")
        if text:
            s.text(text, (x0 + x1) / 2, zf + fh / 2 - 0.02, 0.135 - y, size, ink, (x1 - x0) * 0.86)

    # ------------------------------------------------------------------ parts

    def text(s, t, x, z, out, size, ink="#e8d9a8", maxw=0.0, side=""):
        """Lettering facing out of the wall, or along it (side "L" / "R") for hanging signs."""
        if FAR:
            return
        g = s.game(x, -out, z)
        n = {"": (-s.dn[0], s.dn[1]), "L": (-s.ax[0], s.ax[1]), "R": (s.ax[0], -s.ax[1])}[side]
        SIGNS.append([t, round(g[0], 3), round(g[1], 3), round(g[2], 3), round(n[0], 4), round(n[1], 4), size, ink, round(maxw, 2)])

    def cornice(s, mat, x0, x1, z, steps, ret=True):
        """Stacked mouldings from z up: steps of (out, height)."""
        for out, h in steps:
            e = out * 0.6 if ret else 0.0
            s.box(mat, x0 - e, x1 + e, z, z + h, out, 0.0, always=True)
            z += h
        return z

    def dentils(s, mat, x0, x1, z, out=0.2, h=0.14, w=0.12, gap=0.42):
        if FAR:
            return
        n = max(1, int((x1 - x0) / gap))
        for i in range(n):
            x = x0 + (i + 0.5) * (x1 - x0) / n
            s.box(mat, x - w / 2, x + w / 2, z, z + h, out, 0.0, "FLR")

    def quoins(s, mat, x, z0, z1, side, out=0.05, a=0.55, b=0.36, h=0.32):
        """Alternate long and short corner stones; side +1 runs right from x, -1 left."""
        if FAR:
            return
        i, z = 0, z0
        while z + h <= z1 + 0.01:
            w = a if i % 2 == 0 else b
            s.box(mat, min(x, x + side * w), max(x, x + side * w), z, z + h - 0.03, out, 0.0, "FLRT")
            z += h
            i += 1

    def pipe(s, x, z0, z1, col="#26282a", out=0.1):
        s.cyl(col, x, -out, z0, z1, 0.05, n=6, cap=False)
        s.box(col, x - 0.12, x + 0.12, z1 - 0.05, z1 + 0.2, out + 0.1, 0.0)

    def lantern(s, x, z, reach=0.85, big=1.0):
        """A four-sided glass lantern on a curved iron bracket: the glass's middle at height z."""
        k = "#1b1c1e"
        r = 0.17 * big
        s.box(k, x - 0.06, x + 0.06, z - 0.75, z - 0.2, 0.05)
        p = [(x, -0.04, z - 0.62), (x, -reach * 0.35, z - 0.6), (x, -reach * 0.8, z - 0.5), (x, -reach, z - 0.34 * big)]
        for a, b in zip(p, p[1:]):
            s.beam(k, a, b, 0.045)
        if not FAR:
            y, zb, zt = -reach, z - 0.26 * big, z + 0.22 * big
            c = lambda q, zz: [(x + q * i, y + q * j, zz) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            lo, hi = c(r * 0.62, zb), c(r, zt)
            for i in range(4):
                j = (i + 1) % 4
                s.f("se_lamp", [lo[i], lo[j], hi[j], hi[i]])
                s.beam(k, lo[i], hi[i], 0.02)
            top, tip = c(r * 1.25, zt), c(r * 0.25, zt + 0.2 * big)
            s.f(k, top[::-1])
            for i in range(4):
                j = (i + 1) % 4
                s.f(k, [top[i], top[j], tip[j], tip[i]])
            s.cyl(k, x, y, zt + 0.18 * big, zt + 0.38 * big, 0.035, 0.0, 5)
            s.box(k, x - r * 0.7, x + r * 0.7, zb - 0.06, zb, reach + r * 0.7, -reach + r * 0.7, "FKLRT")
            g = s.game(x, y, z)
            LAMPS.append([round(v, 2) for v in g] + [round(-s.dn[0], 3), round(s.dn[1], 3)])

    def hanging(s, x, z, out, w, h, col, text="", ink="#d8b45a", size=0.16, edge="#1b1c1e", scroll=True, art=None):
        """A two-sided board hung from an iron arm: z = the arm's height."""
        if FAR:
            return
        k = "#1b1c1e"
        c = out + w / 2 + 0.12
        s.beam(k, (x, 0, z), (x, -(out + w + 0.2), z), 0.05)
        s.box(k, x - 0.05, x + 0.05, z - 0.5, z + 0.5, 0.04)
        s.beam(k, (x, -0.03, z + 0.45), (x, -(out + w) * 0.75, z + 0.03), 0.03)
        if scroll:
            for r, cy, cz in ((0.2, 0.32, z - 0.22), (0.13, out + w * 0.25, z + 0.15)):
                p = [(x, -cy - r * math.cos(a), cz + r * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]]
                for a, b in zip(p, p[1:]):
                    s.beam(k, a, b, 0.025)
        y0, y1, zt = -(c + w / 2), -(c - w / 2), z - 0.12
        for a, t, m in ((0.0, 0.06, edge), (0.05, 0.075, col)):
            xa, xb, ya, yb, za, zb = x - t / 2, x + t / 2, y0 + a, y1 - a, zt - h + a, zt - a
            s.f(m, [(xa, yb, za), (xa, ya, za), (xa, ya, zb), (xa, yb, zb)])
            s.f(m, [(xb, ya, za), (xb, yb, za), (xb, yb, zb), (xb, ya, zb)])
            if a == 0.0:
                s.f(m, [(xa, ya, za), (xb, ya, za), (xb, ya, zb), (xa, ya, zb)])
                s.f(m, [(xa, ya, zb), (xb, ya, zb), (xb, yb, zb), (xa, yb, zb)])
        for yy in (y0 + 0.12, y1 - 0.12):
            s.beam(k, (x, yy, zt), (x, yy, z), 0.02)
        zc = zt - h / 2
        if art:
            for sg in (-1, 1):
                xx = x + sg * 0.043
                for col2, r1, r2, dz, n in art:
                    p = [(-c + r1 * math.cos(2 * math.pi * i / n + math.pi / 2), zc + dz + r2 * math.sin(2 * math.pi * i / n + math.pi / 2)) for i in range(n)]
                    if sg < 0:
                        p = [p[0]] + p[:0:-1]
                    s.f(col2, [(xx, a, b) for a, b in p])
                    xx += sg * 0.004
            zc = zt - h + 0.16
        if text:
            s.text(text, x - 0.045, zc, c, size, ink, w * 0.86, "L")
            s.text(text, x + 0.045, zc, c, size, ink, w * 0.86, "R")

    def railing(s, x0, x1, z, h, out, col="#1b1c1e", gap=0.14, floor=True):
        """A small iron balcony."""
        if FAR:
            return
        if floor:
            s.box(col, x0, x1, z - 0.06, z, out)
        for zz in (z + 0.06, z + h - 0.03):
            s.box(col, x0, x1, zz, zz + 0.03, out, -out + 0.03, "FKTB")
        n = max(2, int((x1 - x0) / gap))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            s.box(col, x - 0.01, x + 0.01, z, z + h, out, -out + 0.02, "FKLR" if i in (0, n) else "FL")
        for x in (x0, x1):
            for zz in (z + 0.06, z + h - 0.03):
                s.beam(col, (x, 0, zz), (x, -out, zz), 0.03)

    def pots(s, x, y, z, n=3, gap=0.34, along="x"):
        for i in range(n):
            d = (i - (n - 1) / 2) * gap
            s.cyl("#a4603f", x + (d if along == "x" else 0), y + (0 if along == "x" else d), z, z + 0.5, 0.13, 0.1, 6)

    def chimney(s, mat, x, y, z0, z1, w=1.0, d=0.6, n=3):
        s.box(mat, x - w / 2, x + w / 2, z0, z1, -(y - d / 2), y + d / 2, "FKLRT", always=True)
        s.box(mat, x - w / 2 - 0.06, x + w / 2 + 0.06, z1 - 0.3, z1 - 0.12, -(y - d / 2 - 0.06), y + d / 2 + 0.06, "FKLRTB")
        s.pots(x, y, z1, n, along="x" if w >= d else "y")

    def flowers(s, x0, x1, z, out, box="#24272a", cols=("#c8455a", "#e8e2d8", "#b05aa0", "#4f7a3a", "#5d8a42")):
        """A window box of low flowers."""
        if FAR:
            return
        s.box(box, x0, x1, z - 0.2, z, out + 0.24, -out)
        n = max(3, int((x1 - x0) / 0.13))
        for i in range(n):
            s.blob(rng.choice(cols), x0 + (i + 0.5) * (x1 - x0) / n, -out - 0.12 + rng.uniform(-0.05, 0.05), z + 0.05 + rng.uniform(0, 0.06), rng.uniform(0.07, 0.11))

    def blob(s, col, x, y, z, r):
        if FAR:
            return
        e = [(x + r, y, z), (x, y + r, z), (x - r, y, z), (x, y - r, z)]
        t, b = (x, y, z + r), (x, y, z - r)
        for i in range(4):
            j = (i + 1) % 4
            s.f(col, [e[i], e[j], t])
            s.f(col, [e[j], e[i], b])

    def dormer(s, x, y, z, w, h, col="#e6e3d8", roof="ch_slate", flat=True, depth=1.6):
        """A sash dormer standing on a roof: its face at y."""
        s.box(col, x - w / 2, x + w / 2, z, z + h, -y, y + depth, "FLR", always=True)
        s.box(roof, x - w / 2 - 0.12, x + w / 2 + 0.12, z + h, z + h + 0.1, -(y - 0.15), y + depth, "FLRTB", always=True)
        if FAR:
            s.rect(("se_glass", "#000000"), x - w / 2 + 0.12, x + w / 2 - 0.12, z + 0.12, z + h - 0.1, y - 0.03)
            return
        o = Op(x, w - 0.24, z + 0.12, h - 0.22)
        s.rect(("se_glass", rng.choice(["#000000", "#ffb060", "#000000"])), o.x0, o.x1, o.z0, o.z1, y - 0.02)
        s.bars(o, col, y - 0.02, 1, 1)

    # ------------------------------------------------------------------ more parts for the College Yard to Eagle Tavern half

    def awning(s, x0, x1, z, out, drop, col, stripe=None, val=0.22):
        """A sloping shop blind from height z at the wall, `out` over the pavement, with a hanging edge."""
        n = 1 if FAR or not stripe else max(2, int((x1 - x0) / 0.32))
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            c = stripe if stripe and i % 2 else col
            s.f(c, [(a, -out, z - drop), (b, -out, z - drop), (b, 0, z), (a, 0, z)])
            s.f(c, [(a, -out, z - drop - val), (b, -out, z - drop - val), (b, -out, z - drop), (a, -out, z - drop)])
            if not FAR:
                s.f(c, [(a, 0, z - 0.02), (b, 0, z - 0.02), (b, -out, z - drop - 0.02), (a, -out, z - drop - 0.02)])
                s.f(c, [(b, -out + 0.01, z - drop - val), (a, -out + 0.01, z - drop - val), (a, -out + 0.01, z - drop), (b, -out + 0.01, z - drop)])
        if not FAR:
            s.f(col, [(x0, 0, z), (x0, 0, z - 0.02), (x0, -out, z - drop - 0.02), (x0, -out, z - drop)])
            s.f(col, [(x1, -out, z - drop), (x1, -out, z - drop - 0.02), (x1, 0, z - 0.02), (x1, 0, z)])

    def rustic(s, mat, x0, x1, z0, z1, ops=(), h=0.42, out=0.045, gap=0.035, y=0.0):
        """Cut-stone courses with open joints on a wall, stopped at the openings."""
        if FAR:
            return
        z = z0
        while z + h * 0.6 <= z1:
            t = min(z + h, z1) - gap
            xs = sorted([(o.x0 - 0.02, o.x1 + 0.02) for o in ops if o.z0 < t and o.top > z])
            a = x0
            for c in xs + [(x1, x1)]:
                if c[0] - a > 0.12:
                    s.box(mat, a, c[0], z, t, out - y, y, "FTB" if z > 1.5 else "FT")
                a = max(a, c[1])
            z += h

    def surround(s, o, col, w=0.16, out=0.05, y=0.0, sill=True):
        """A flat painted band round a window."""
        s.box(col, o.x0 - w, o.x0, o.z0 - 0.02, o.z1 + w, out - y, y, "FLR")
        s.box(col, o.x1, o.x1 + w, o.z0 - 0.02, o.z1 + w, out - y, y, "FLR")
        s.box(col, o.x0, o.x1, o.z1, o.z1 + w, out - y, y, "FTB")
        if sill:
            s.box(col, o.x0 - w - 0.05, o.x1 + w + 0.05, o.z0 - 0.13, o.z0, out + 0.06 - y, y, "FLRTB")

    def spikes(s, x0, x1, z, h, y, col="#1b1c1e", gap=0.17):
        """A run of iron area railings with pointed heads, standing at depth y."""
        if FAR:
            s.f(col, [(x0, y, z + h * 0.82), (x1, y, z + h * 0.82), (x1, y, z + h * 0.88), (x0, y, z + h * 0.88)])
            return
        for zz in (z + 0.12, z + h * 0.82):
            s.box(col, x0, x1, zz, zz + 0.035, -y + 0.018, y + 0.018, "FKTB")
        n = max(2, int((x1 - x0) / gap))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            for a, b in (((x - 0.011, y), (x + 0.011, y)), ((x, y + 0.011), (x, y - 0.011)), ((x + 0.011, y), (x - 0.011, y))):
                s.f(col, [(a[0], a[1], z), (b[0], b[1], z), (b[0], b[1], z + h - 0.09), (a[0], a[1], z + h - 0.09)])
            s.f(col, [(x - 0.028, y, z + h - 0.09), (x + 0.028, y, z + h - 0.09), (x, y, z + h)])
            s.f(col, [(x + 0.028, y, z + h - 0.09), (x - 0.028, y, z + h - 0.09), (x, y, z + h)])

    def timber(s, col, segs, t=0.16, y=0.0):
        """Half-timbering: straight bars (x0, z0, x1, z1[, thickness]) lying on the wall."""
        for g in segs:
            s.beam(col, (g[0], y - 0.02, g[1]), (g[2], y - 0.02, g[3]), g[4] if len(g) > 4 else t, 0.07, always=True)

    def bay(s, mat, c, w, w1, out, z0, z1, wz0, wh, col="#ecebe4", nx=1, nz=3, roof=None, base=None):
        """A three-sided bay window: half widths w at the wall and w1 at the face."""
        pts = [(c - w, 0), (c - w1, -out), (c + w1, -out), (c + w, 0)]
        if FAR:
            s.box(mat, c - w * 0.9, c + w * 0.9, z0, z1, out * 0.8, always=True)
            s.rect(("se_glass", "#000000"), c - w1, c + w1, wz0, wz0 + wh, -out * 0.8 - 0.03)
            return
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            a, b, i = s.game(x0, y0, 0), s.game(x1, y1, 0), s.game(c, 3, 0)
            B = Frame((a[0], a[2]), (b[0], b[2]), (i[0], i[2]), s.y0)
            o = Op(B.W / 2, B.W - 0.16, wz0, wh)
            B.wall(mat, 0, B.W, z0, z1, [o], t=0.07)
            B.sash(o, col, nx if B.W > 0.7 else 0, nz, None, t=0.07)
            B.box(mat, -0.02, B.W + 0.02, z1 - 0.12, z1, 0.09)
            B.box(mat, -0.02, B.W + 0.02, wz0 - 0.09, wz0, 0.06)
        s.f(roof or mat, [(x, y, z1) for x, y in pts])
        s.f(base or mat, [(x, y, z0) for x, y in pts][::-1])
        if base:
            low = [(c - w * 0.6, 0), (c - w1 * 0.6, -out * 0.3), (c + w1 * 0.6, -out * 0.3), (c + w * 0.6, 0)]
            for i in range(3):
                s.f(base, [(*low[i], z0 - 0.42), (*low[i + 1], z0 - 0.42), (*pts[i + 1], z0), (*pts[i], z0)])

    def curved(s, mat, c, w, out, z0, z1, ops=None, n=5):
        """Points of a shallow curved bow from wall to wall, n facets: returns frames for the facets."""
        R = (w * w / 4 + out * out) / (2 * out)
        t0 = math.asin(w / 2 / R)
        p = [(c + R * math.sin(-t0 + 2 * t0 * i / n), -(R * math.cos(-t0 + 2 * t0 * i / n) - (R - out))) for i in range(n + 1)]
        out_ = []
        for (x0, y0), (x1, y1) in zip(p, p[1:]):
            a, b, i = s.game(x0, y0, 0), s.game(x1, y1, 0), s.game(c, 4, 0)
            out_.append(Frame((a[0], a[2]), (b[0], b[2]), (i[0], i[2]), s.y0))
        return p, out_

    def scurve(s, x, z, r=0.2, col="#1b1c1e"):
        """An S-shaped iron wall tie."""
        if FAR:
            return
        p = [(x + r * 0.55 * math.cos(math.radians(a)), z + r * 0.5 + r * 0.5 * math.sin(math.radians(a))) for a in (20, 75, 135, 200, 270)]
        p += [(x + r * 0.55 * math.cos(math.radians(a)), z - r * 0.5 + r * 0.5 * math.sin(math.radians(a))) for a in (45, -20, -90, -150, -200)]
        for a, b in zip(p, p[1:]):
            s.beam(col, (a[0], -0.03, a[1]), (b[0], -0.03, b[1]), 0.05, 0.03)


# -------------------------------------------------------------------------------- walls that turn a corner
def offs(pts, d):
    """An open run of game x, z points (left to right seen from outside) moved d metres outwards, corners mitred."""
    b = [(p[0], -p[1]) for p in pts]
    ns = []
    for p, q in zip(b, b[1:]):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        ns.append(((q[1] - p[1]) / L, -(q[0] - p[0]) / L))
    out = []
    for i, p in enumerate(b):
        m, n = ns[max(0, i - 1)], ns[min(len(ns) - 1, i)]
        c = max(0.5, 1 + m[0] * n[0] + m[1] * n[1])
        out.append((p[0] + (m[0] + n[0]) / c * d, -(p[1] + (m[1] + n[1]) / c * d)))
    return out


def band(mat, pts, y0, z0, z1, out, inn=0.0, faces="FTB", always=False):
    """A moulding that follows a run of points round a corner: front at `out`, back at `inn` metres outside the line."""
    if FAR and not always:
        return
    a, b = offs(pts, out), offs(pts, inn) if inn else list(pts)
    for i in range(len(pts) - 1):
        if "F" in faces:
            face(mat, [wpt(*a[i], y0 + z0), wpt(*a[i + 1], y0 + z0), wpt(*a[i + 1], y0 + z1), wpt(*a[i], y0 + z1)])
        if "T" in faces:
            face(mat, [wpt(*a[i], y0 + z1), wpt(*a[i + 1], y0 + z1), wpt(*b[i + 1], y0 + z1), wpt(*b[i], y0 + z1)])
        if "B" in faces:
            face(mat, [wpt(*b[i], y0 + z0), wpt(*b[i + 1], y0 + z0), wpt(*a[i + 1], y0 + z0), wpt(*a[i], y0 + z0)])
    for i, s in ((0, "L"), (-1, "R")):
        if s in faces:
            q = [wpt(*b[i], y0 + z0), wpt(*a[i], y0 + z0), wpt(*a[i], y0 + z1), wpt(*b[i], y0 + z1)]
            face(mat, q if s == "L" else q[::-1])


def smooth(pts, n=2):
    """Corner cutting: a run of points made into a curve, its two ends kept."""
    for _ in range(n):
        o = [pts[0]]
        for p, q in zip(pts, pts[1:]):
            o += [_mid(p, q, 0.25), _mid(p, q, 0.75)]
        pts = [o[0]] + o[2:-2] + [pts[-1]]
    return pts


def walk(pts, d):
    """The point d metres along a run of points."""
    for p, q in zip(pts, pts[1:]):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        if d <= L:
            return _mid(p, q, d / L)
        d -= L
    return pts[-1]


# -------------------------------------------------------------------------------- bodies and roofs
def _ccw(ring):
    a = sum(ring[i][0] * -ring[(i + 1) % len(ring)][1] + ring[(i + 1) % len(ring)][0] * ring[i][1] for i in range(len(ring)))
    return ring if a > 0 else ring[::-1]


def body(mat, ring, z0, z1, skip=(), edges=None, cap=None):
    """The walls round a mapped outline (game x, z points) from z0 to z1 (absolute), leaving out the edges in `skip`
    (pairs of ring points) and using edges[(p, q)] materials where given; `cap` is a flat roof."""
    r = _ccw([tuple(p) for p in ring])
    sk = {frozenset((tuple(a), tuple(b))) for a, b in skip}
    ed = {frozenset((tuple(a), tuple(b))): m for (a, b), m in (edges or {}).items()}
    for i in range(len(r)):
        p, q = r[i], r[(i + 1) % len(r)]
        k = frozenset((p, q))
        if k in sk:
            continue
        face(ed.get(k, mat), [wpt(*p, z0), wpt(*q, z0), wpt(*q, z1), wpt(*p, z1)])
        dx, dy = q[0] - p[0], -(q[1] - p[1])
        L = math.hypot(dx, dy)
        if k in ed or REAR is None or L < 2.4 or (dy * REAR[0] - dx * REAR[1]) / L < 0.7:
            continue
        nx, ny = dy / L, -dx / L
        n = max(1, int(L / 2.6))
        z = z0 + 2.4
        while z + 1.8 < z1:
            for j in range(n):
                c = (j + 0.5) / n * L
                for mt, hw, a, b, out in (("#dcdad0", 0.6, -0.1, 1.6, 0.03), (("se_glass", "#ffb060" if (i + j) % 3 == 0 else "#000000"), 0.47, 0.06, 1.46, 0.05)):
                    P = lambda t, h: (p[0] - O[0] + dx / L * t + nx * out, -(p[1] - O[1]) + dy / L * t + ny * out, h)
                    face(mt, [P(c - hw, z + a), P(c + hw, z + a), P(c + hw, z + b), P(c - hw, z + b)])
            z += 2.9
    if cap:
        face(cap, [wpt(*p, z1) for p in r])


def _mid(a, b, t=0.5):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(2))


def roof(mat, wall, quad, z, rise, kind="x", over=0.25, rear=None):
    """A pitched roof on four corners (game x, z: front left, front right, back right, back left; seen from the front).
    kind "x": ridge along the front; "y": gable to the front; "hip"; "mansard" (steep lower slopes, hipped top)."""
    A, B, C, D = [tuple(p) for p in quad]
    P = lambda p, h: wpt(p[0], p[1], h)

    def ext(p, q, d):        # p moved d metres away from q
        L = math.hypot(p[0] - q[0], p[1] - q[1])
        return (p[0] + (p[0] - q[0]) / L * d, p[1] + (p[1] - q[1]) / L * d)

    if kind == "x":
        a, b = _mid(A, D), _mid(B, C)
        h = math.hypot(A[0] - D[0], A[1] - D[1]) / 2
        dz = over * rise / h
        A2, D2, B2, C2 = ext(A, D, over), ext(D, A, over), ext(B, C, over), ext(C, B, over)
        face(mat, [P(A2, z - dz), P(B2, z - dz), P(b, z + rise), P(a, z + rise)])
        face(mat, [P(C2, z - dz), P(D2, z - dz), P(a, z + rise), P(b, z + rise)])
        face(wall, [P(D, z), P(A, z), P(a, z + rise - 0.05)])
        face(wall, [P(B, z), P(C, z), P(b, z + rise - 0.05)])
    elif kind == "y":
        a, b = _mid(A, B), _mid(D, C)
        h = math.hypot(A[0] - B[0], A[1] - B[1]) / 2
        dz = over * rise / h
        a2, b2 = ext(a, b, over), ext(b, a, over)
        A2, B2 = ext(ext(A, B, over), D, over), ext(ext(B, A, over), C, over)
        C2, D2 = ext(ext(C, D, over), B, over), ext(ext(D, C, over), A, over)
        face(mat, [P(B2, z - dz), P(C2, z - dz), P(b2, z + rise), P(a2, z + rise)])
        face(mat, [P(D2, z - dz), P(A2, z - dz), P(a2, z + rise), P(b2, z + rise)])
        if wall:
            face(wall, [P(A, z), P(B, z), P(a, z + rise - 0.05)])
        if wall or rear:
            face(rear or wall, [P(C, z), P(D, z), P(b, z + rise - 0.05)])
        # undersides of the overhang
        face("#4a443c", [P(A2, z - dz - 0.02), P(D2, z - dz - 0.02), P(b2, z + rise - 0.04), P(a2, z + rise - 0.04)])
        face("#4a443c", [P(C2, z - dz - 0.02), P(B2, z - dz - 0.02), P(a2, z + rise - 0.04), P(b2, z + rise - 0.04)])
    else:
        base, zz = [A, B, C, D], z
        if kind == "mansard":
            inn = 0.75
            h1 = rise * 0.72
            ins = _inset(base, inn)
            for i in range(4):
                j = (i + 1) % 4
                face(mat, [P(base[i], z), P(base[j], z), P(ins[j], z + h1), P(ins[i], z + h1)])
            base, zz, rise = ins, z + h1, rise - h1
        A, B, C, D = base
        w, d = math.hypot(A[0] - B[0], A[1] - B[1]), math.hypot(A[0] - D[0], A[1] - D[1])
        if w >= d:
            t = min(0.49, d / 2 / w)
            a, b = _mid(_mid(A, D), _mid(B, C), t), _mid(_mid(A, D), _mid(B, C), 1 - t)
            fs = [[A, B, b, a], [B, C, b], [C, D, a, b], [D, A, a]]
        else:
            t = min(0.49, w / 2 / d)
            a, b = _mid(_mid(A, B), _mid(D, C), t), _mid(_mid(A, B), _mid(D, C), 1 - t)
            fs = [[A, B, a], [B, C, b, a], [C, D, b], [D, A, a, b]]
        for f in fs:
            face(mat, [P(p, zz + (rise if p in (a, b) else 0.0)) for p in f])


def _inset(q, d):
    out = []
    for i in range(4):
        p, a, b = q[i], q[(i + 1) % 4], q[i - 1]
        la, lb = math.hypot(a[0] - p[0], a[1] - p[1]), math.hypot(b[0] - p[0], b[1] - p[1])
        out.append((p[0] + (a[0] - p[0]) / la * d + (b[0] - p[0]) / lb * d, p[1] + (a[1] - p[1]) / la * d + (b[1] - p[1]) / lb * d))
    return out


# -------------------------------------------------------------------------------- export

def export(path, name):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name)
    me.from_pydata(_V, [], _F)
    for k in _mats:
        m = bpy.data.materials.get(k) or bpy.data.materials.new(k)
        me.materials.append(m)
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    i = 0
    for p, mi, c in zip(me.polygons, _M, _C):
        p.material_index = mi
        for _ in range(p.loop_total):
            ca.data[i].color = c
            i += 1
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = 0
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    # the same corner met by several faces of one surface is shared, which keeps the file small
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0001)
    bm.to_mesh(me)
    bm.free()
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_materials="EXPORT",
                              export_image_format="NONE", export_vertex_color="ACTIVE", export_texcoords=False)
    return "%s: %d tris, %d materials (%s)" % (name, sum(len(p.vertices) - 2 for p in me.polygons), len(me.materials), " ".join(_mats))
