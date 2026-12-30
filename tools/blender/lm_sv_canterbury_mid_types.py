# Shared house types for Canterbury Street, Gillingham: a self-contained street-front kit plus one function,
# `house`, that builds any terrace house, shop or corner on its mapped outline from a short row of options.
# Plain Python (run it with python -I): it writes .glb files itself and needs neither Blender nor numpy.
#
#   import lm_sv_canterbury_mid_types as T
#   T.reset((x, z))                                  # start a group; its origin in game metres
#   T.house(ring, (p, q), y0, wall=T.R("#eeeeee"), up=[(.5, "sash")], gf=[("cant", .3, 2.0), ("door", .8, "#223355")])
#   T.write("group.glb")                             # then T.FAR = True, same calls again, T.write("group_far.glb")
#   T.SIGNS                                          # lettering, drawn in the game as Label3D
#
# ring: the mapped outline (game x, z); (p, q): its street wall; y0: height of the pavement at the door.
# In a Frame x runs left to right along the wall seen from outside, y goes into the building, z is up from y0.
# Materials are keys that scripts/lm_sv_canterbury_mid.gd registers. Every textured one is tinted by the mesh colour:
# R render, B red or brown brick, K yellow stock brick, S slates, C clay tiles, W boarding, Q stone, G flat concrete.
import json, math, random, struct

P = "lm_sv_canterbury_mid_"
R = lambda c="#e9e6dc": (P + "render", c)
def _painted(c):
    """Pale and blue bricks are painted ones: the brick photo, tinted that far, turns to noise, so they get the smooth surface."""
    r, g, b = (int(c[i:i + 2], 16) for i in (1, 3, 5))
    return b > r + 8 or (min(r, g, b) > 0.64 * max(r, g, b) and max(r, g, b) > 170)


B = lambda c="#8c5743": (P + ("render" if _painted(c) else "brick"), c)
def _calm(c):
    """Stock brick a quarter nearer to grey-brown: pure yellow glares on a large wall."""
    return "#" + "".join("%02x" % round(int(c[i:i + 2], 16) * 0.72 + g * 0.28) for i, g in ((1, 0x8c), (3, 0x80), (5, 0x6e)))


K = lambda c="#b09a6c": (P + ("render" if _painted(c) else "stock"), c if _painted(c) else _calm(c))
S = lambda c="#5b5e64": (P + "slate", c)
C = lambda c="#7a4a38": (P + "tile", c)
W = lambda c="#e6e6e0": (P + "board", c)
Q = lambda c="#c9c2ae": (P + "stone", c)
G = lambda c="#77787a": (P + "conc", c)

FAR = False
BASE = -0.9                # how far the side and rear walls of the next building go down (below the lowest ground round it)
REAR = None               # the way into the building from its street front: walls facing that way get plain back windows
O = (0.0, 0.0)             # group origin, game x, z
_V, _F, _M, _C = [], [], [], []
_mats = {}
SIGNS = []                 # lettering for the game: [text, x, y, z, facing x, facing z, letter height, colour, max width]
LAMPS = []                 # lantern positions, for the night lights
COUNT = []                 # [building, triangles]
rng = random.Random(7)


def reset(origin):
    FENCES.clear()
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
    (P + "glass" / P + "inside", "#rrggbb") for a surface that uses its vertex colour."""
    col = (1, 1, 1, 1)
    if isinstance(mat, tuple):
        col = lin(mat[1])
        mat = mat[0]
    elif mat.startswith("#"):
        col = lin(mat)
        mat = P + "paint"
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
    """An opening: x0..x1, z0 up to z1 (the springing if arched). arch: "", "round", "seg" or "point"."""

    def __init__(s, cx, w, z0, h, arch="", rise=0.0):
        s.x0, s.x1, s.z0, s.z1, s.arch = cx - w / 2, cx + w / 2, z0, z0 + h, arch
        s.cx, s.w, s.h = cx, w, h
        s.rise = {"": 0.0, "round": w / 2, "seg": rise or w * 0.15, "point": rise or w * 0.6}[arch]
        s.top = s.z1 + s.rise

    def curve(s, grow=0.0, n=None):
        """Arch points from the right springing over to the left one, `grow` metres larger."""
        if not s.arch:
            return []
        n = n or (12 if s.arch != "seg" else 8)
        a, r = s.w / 2, s.rise
        pts = []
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
                s.f((P + "glass", "#000000"), [(o.x0, y - 0.03, o.z0), (o.x1, y - 0.03, o.z0), (o.x1, y - 0.03, o.z1 + o.rise * 0.7), (o.x0, y - 0.03, o.z1 + o.rise * 0.7)])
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
        s.pane((P + "glass", g), o, y + t)
        k = rng.random()
        if k < 0.45:      # a blind or curtains part drawn, seen through the glass
            h = (o.z1 - o.z0) * rng.uniform(0.18, 0.5)
            if k < 0.2:
                s.rect((P + "inside", "#c9c0ab") if lit else "#8f8d84", o.x0, o.x1, o.z1 - h, o.z1, y + t - 0.012)
            else:
                c = o.w * 0.2
                s.rect((P + "inside", "#b8ab94") if lit else "#7f7d76", o.x0, o.x0 + c, o.z0, o.z1, y + t - 0.012)
                s.rect((P + "inside", "#b8ab94") if lit else "#7f7d76", o.x1 - c, o.x1, o.z0, o.z1, y + t - 0.012)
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
        I = lambda c: (P + "inside", c)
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
        s.pane(P + "clear", o, y)

    def door(s, o, col, y, glazed=0.0, handle="#b8944e", panel=None, leaves=1, light=0.0):
        """A panelled door filling the opening; `glazed` 0..1 is the glazed upper part, `light` a fanlight's height."""
        if FAR:
            return
        zt = o.z1 - light
        s.rect(col, o.x0, o.x1, o.z0, zt, y)
        if light or o.arch:
            g = Op(o.cx, o.w, zt, light, o.arch, o.rise) if o.arch else Op(o.cx, o.w, zt, light)
            s.pane((P + "glass", "#ffb060"), g, y)
            s.box(col, o.x0, o.x1, zt - 0.04, zt + 0.05, 0.05 - y, y, "FTB")
        lw = o.w / leaves
        panel = panel or col
        for k in range(leaves):
            a, b = o.x0 + lw * k + 0.1, o.x0 + lw * (k + 1) - 0.1
            H = zt - o.z0
            if glazed:
                zg = o.z0 + H * (1 - glazed)
                s.rect((P + "glass", "#ffb060"), a, b, zg, zt - 0.14, y - 0.012)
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
        for kind, w in parts:
            w = w / tot * room
            if kind == "w":
                ops.append(("w", Op(x + w / 2, w, riser, zf - 0.08 - riser)))
            elif kind == "d":
                ops.append(("d", Op(x + w / 2, w, 0.02, zf - 0.08 - 0.02)))
            else:
                ops.append(("p", Op(x + w / 2, w, riser, 1.0)))
            x += w + pw
        s.wall(col, x0, x1, base, top - ct, [o for k, o in ops if k != "p"], y=y, t=0.1)
        for k, o in ops:
            if k == "w":
                s.display(o, y + 0.1, back, goods)
                s.frame(o, trim, y + 0.1, 0.06, 0.05)
                m = mull if mull is not None else max(0, int(round(o.w / 0.95)) - 1)
                s.bars(o, trim, y + 0.1, m, 0, 0.055, 0.045)
                if lights:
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

    def pots(s, x, y, z, n=3, gap=0.34, along="x"):
        for i in range(n):
            d = (i - (n - 1) / 2) * gap
            s.cyl("#a4603f", x + (d if along == "x" else 0), y + (0 if along == "x" else d), z, z + 0.5, 0.13, 0.1, 6)

    def chimney(s, mat, x, y, z0, z1, w=1.0, d=0.6, n=3):
        s.box(mat, x - w / 2, x + w / 2, z0, z1, -(y - d / 2), y + d / 2, "FKLRT", always=True)
        s.box(mat, x - w / 2 - 0.06, x + w / 2 + 0.06, z1 - 0.3, z1 - 0.12, -(y - d / 2 - 0.06), y + d / 2 + 0.06, "FKLRTB")
        s.pots(x, y, z1, n, along="x" if w >= d else "y")

    def dormer(s, x, y, z, w, h, col="#e6e3d8", roof=P + "slate", flat=True, depth=1.6):
        """A sash dormer standing on a roof: its face at y."""
        s.box(col, x - w / 2, x + w / 2, z, z + h, -y, y + depth, "FLR", always=True)
        s.box(roof, x - w / 2 - 0.12, x + w / 2 + 0.12, z + h, z + h + 0.1, -(y - 0.15), y + depth, "FLRTB", always=True)
        if FAR:
            s.rect((P + "glass", "#000000"), x - w / 2 + 0.12, x + w / 2 - 0.12, z + 0.12, z + h - 0.1, y - 0.03)
            return
        o = Op(x, w - 0.24, z + 0.12, h - 0.22)
        s.rect((P + "glass", rng.choice(["#000000", "#ffb060", "#000000"])), o.x0, o.x1, o.z0, o.z1, y - 0.02)
        s.bars(o, col, y - 0.02, 1, 1)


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
                for mt, hw, a, b, out in (("#dcdad0", 0.6, -0.1, 1.6, 0.03), ((P + "glass", "#ffb060" if (i + j) % 3 == 0 else "#000000"), 0.47, 0.06, 1.46, 0.05)):
                    P = lambda t, h: (p[0] - O[0] + dx / L * t + nx * out, -(p[1] - O[1]) + dy / L * t + ny * out, h)
                    face(mt, [P(c - hw, z + a), P(c + hw, z + a), P(c + hw, z + b), P(c - hw, z + b)])
            z += 2.9
    if cap:
        face(cap, [wpt(*p, z1) for p in r])


def _mid(a, b, t=0.5):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(2))


def roof(mat, wall, quad, z, rise, kind="x", over=0.25, rear=None, chop=None):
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
        if chop:                 # a splayed corner: (corner, point on the front, point on the side)
            c0, p1, p2 = [tuple(q) for q in chop]
            c0 = min(A, B, key=lambda q: math.dist(q, c0))
            n = 0
            for f in fs:
                if c0 in f:
                    f[f.index(c0)] = p1 if A in f and B in f or (c0 == A and B in f) or (c0 == B and A in f) else p2
                    n += 1
            top = (a if w < d or c0 == A else b)
            fs.append([p2, p1, top] if c0 == A else [p1, p2, top])
        for f in fs:
            face(mat, [P(p, zz + (rise if p in (a, b) else 0.0)) for p in f])


def _inset(q, d):
    out = []
    for i in range(4):
        p, a, b = q[i], q[(i + 1) % 4], q[i - 1]
        la, lb = math.hypot(a[0] - p[0], a[1] - p[1]), math.hypot(b[0] - p[0], b[1] - p[1])
        out.append((p[0] + (a[0] - p[0]) / la * d + (b[0] - p[0]) / lb * d, p[1] + (a[1] - p[1]) / la * d + (b[1] - p[1]) / lb * d))
    return out


# -------------------------------------------------------------------------------- house types

# upper-floor windows: width, height, sill above the floor, glazing bars across and up, arch
WIN = {
    "sash": (0.95, 1.6, 0.6, 0, 1, ""), "sash2": (1.0, 1.6, 0.6, 1, 1, ""), "sasha": (0.95, 1.45, 0.6, 0, 1, "seg"),
    "sashr": (0.8, 1.3, 0.6, 0, 1, "round"), "tall": (1.05, 1.75, 0.5, 0, 1, ""), "slim": (0.62, 1.4, 0.65, 0, 1, ""),
    "c1": (0.8, 1.1, 0.95, 0, 0, ""), "c2": (1.25, 1.2, 0.85, 1, 0, ""), "c3": (1.8, 1.25, 0.85, 2, 0, ""),
    "c4": (2.5, 1.25, 0.85, 3, 0, ""), "sq": (0.7, 0.7, 1.35, 0, 0, ""), "c2h": (1.25, 0.9, 1.15, 1, 0, ""),
}


def lite(o, F, y=0.0, col="#ecebe4", nx=0, nz=1, sill="#dedbd0", t=0.13, head=None):
    F.sash(o, col, nx, nz, sill, y=y, t=t)
    if head and not FAR:
        if o.arch:
            F.arch_band(head, o, 0.17, 0.035, y, foot=False)
        else:
            F.box(head, o.x0 - 0.12, o.x1 + 0.12, o.z1, o.z1 + 0.2, 0.035 - y, y, "FLRTB")


def bay(F, x, w, d, z0, z1, wall, trim="#ecebe4", y=0.0, square=False, roof=None, rise=0.0, win=(0.75, 1.6), cornice=0.16,
        foot=True, nx=0, nz=1, frame=None):
    """A canted (or square) bay standing `d` out from the wall plane `y`, with one window row from win[0] to win[0] + win[1]
    (above z0). `win` may be a list for a bay of two storeys. roof: a material for a small hipped cap `rise` high, else flat."""
    c = d * (0.12 if square else 0.8)
    pts = [(x - w / 2, y), (x - w / 2 + c, y - d), (x + w / 2 - c, y - d), (x + w / 2, y)]
    g = [(F.game(a, b, 0)[0], F.game(a, b, 0)[2]) for a, b in pts]
    inside = F.game(x, y + 3, 0)
    rows = win if isinstance(win, list) else [win]
    for a, b in zip(g, g[1:]):
        f = Frame(a, b, (inside[0], inside[2]), F.y0)
        ops = []
        if f.W > 0.45:
            m = 0.1 if f.W < 1.2 else 0.12
            ops = [Op(f.W / 2, f.W - 2 * m, z0 + s, h) for s, h in rows]
        f.wall(wall, 0, f.W, z0 - (0.9 if foot else 0), z1, ops, t=0.09)
        for o in ops:
            wide = o.w > 1.25
            lite(o, f, 0.0, frame or "#ecebe4", max(nx, 1 if wide else 0), nz, trim, 0.09)
    e = 0.1
    top = [(x - w / 2 - e, y), (x - w / 2 + c - e * .5, y - d - e), (x + w / 2 - c + e * .5, y - d - e), (x + w / 2 + e, y)]
    zc = z1 + cornice
    for a, b in zip(top, top[1:]):
        F.f(trim, [(a[0], a[1], z1), (b[0], b[1], z1), (b[0], b[1], zc), (a[0], a[1], zc)])
    F.f(trim, [(p[0], p[1], z1) for p in top[::-1]])
    if roof and rise:
        r0, r1 = (x - w * 0.22, y, zc + rise), (x + w * 0.22, y, zc + rise)
        F.f(roof, [(*top[0], zc), (*top[1], zc), r0])
        F.f(roof, [(*top[1], zc), (*top[2], zc), r1, r0])
        F.f(roof, [(*top[2], zc), (*top[3], zc), r1])
    else:
        F.f(roof or trim, [(*p, zc) for p in top])
    if not foot:
        F.f(trim, [(p[0], p[1], z0) for p in pts[::-1]])


def shutter(F, x0, x1, z0, z1, col, y=0.0):
    """A closed roller shutter, with a box above it."""
    if FAR:
        F.rect(col, x0, x1, z0, z1, y - 0.04)
        return
    n = max(4, int((z1 - z0) / 0.24))
    r = lin(col)
    dark = "#" + "".join("%02x" % max(0, int(int(col[i:i + 2], 16) * 0.8)) for i in (1, 3, 5))
    for i in range(n):
        a = z0 + (z1 - z0) * i / n
        b = z0 + (z1 - z0) * (i + 1) / n
        F.rect(col, x0, x1, a, b - 0.05, y - 0.04)
        F.rect(dark, x0, x1, b - 0.05, b, y - 0.03)
    for a, b in ((x0 - 0.05, x0 + 0.02), (x1 - 0.02, x1 + 0.05)):
        F.box(dark, a, b, z0, z1, 0.08 - y, y, "FLR")


def shop(F, x0, x1, top=3.1, col="#ecebe4", fascia="#30343a", text="", ink="#efece2", parts=(("w", 1.6), ("d", 1.0)), shut=None,
         y=0.0, riser=0.45, fh=0.55, size=0.27, base=-0.9, dcol=None, back="#6a6156", lights=1, awning=None, wall=None):
    """A shop front: parts are ("w", width) glass, ("d", width) door, ("s", width) closed shutter, ("p", width) blank pier."""
    zf = top - fh - 0.1
    pw = 0.16
    room = (x1 - x0) - pw * (len(parts) + 1)
    tot = float(sum(p[1] for p in parts))
    x, ops = x0 + pw, []
    for p in parts:
        w = p[1] / tot * room
        ops.append((p, Op(x + w / 2, w, riser if p[0] == "w" else 0.02, zf - (riser if p[0] == "w" else 0.02))))
        x += w + pw
    F.wall(wall or col, x0, x1, base, top, [o for p, o in ops if p[0] in "wd"], y=y, t=0.1)
    for p, o in ops:
        c = p[2] if len(p) > 2 else None
        if p[0] == "w" and not FAR:
            F.display(o, y + 0.1, back, deep=0.6)
            F.frame(o, col, y + 0.1, 0.055, 0.05)
            F.bars(o, col, y + 0.1, max(0, int(round(o.w / 1.1)) - 1), 0, 0.05, 0.045)
            if lights:
                zt = o.z0 + (o.z1 - o.z0) * 0.78
                F.rect(col, o.x0, o.x1, zt - 0.025, zt + 0.025, y + 0.05)
        elif p[0] == "d" and not FAR:
            F.door(o, c or dcol or col, y + 0.1, glazed=0.62, light=max(0.0, (o.z1 - o.z0) - 2.1))
        elif p[0] == "s":
            shutter(F, o.x0, o.x1, o.z0, o.z1, c or shut or "#8d9194", y)
    F.box(fascia, x0, x1, zf, top - 0.1, 0.13 - y, y, always=True)
    F.box(col, x0, x1, top - 0.1, top, 0.2 - y, y, "FTB")
    if awning and not FAR:
        F.f(awning, [(x0 + 0.1, y - 1.0, zf - 0.35), (x1 - 0.1, y - 1.0, zf - 0.35), (x1 - 0.1, y - 0.1, zf), (x0 + 0.1, y - 0.1, zf)])
        F.f(awning, [(x1 - 0.1, y - 1.0, zf - 0.37), (x0 + 0.1, y - 1.0, zf - 0.37), (x0 + 0.1, y - 0.1, zf - 0.02), (x1 - 0.1, y - 0.1, zf - 0.02)])
        F.rect(awning, x0 + 0.1, x1 - 0.1, zf - 0.55, zf - 0.35, y - 1.0)
    if text:
        F.text(text, (x0 + x1) / 2, zf + (fh) / 2, 0.145 - y, min(size, fh * 0.6), ink, (x1 - x0) * 0.86)


def _clip(poly, d, keep_low):
    """The part of a polygon (x, y) with y below (or above) d."""
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        ia, ib = (a[1] <= d) == keep_low, (b[1] <= d) == keep_low
        if ia:
            out.append(a)
        if ia != ib:
            t = (d - a[1]) / (b[1] - a[1])
            out.append((a[0] + (b[0] - a[0]) * t, d))
    return out


def _span(poly, d):
    xs = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] - d) * (b[1] - d) < 0:
            xs.append(a[0] + (b[0] - a[0]) * (d - a[1]) / (b[1] - a[1]))
    return (min(xs), max(xs)) if len(xs) > 1 else None


def _walls(F, poly, z0, z1, mat, skip_y=None, side=None, windows=True, cap=None, low=()):
    """Walls round a polygon given in the frame, leaving out the edge that lies along y = skip_y."""
    n = len(poly)
    A = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    if A < 0:
        poly = poly[::-1]
    for e in [e for p, q, zs in low for e in (p, q)]:       # a shop front that ends part-way along a wall: cut the wall there
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]
            if min(math.dist(a, e), math.dist(e, b)) > 0.05 and math.dist(a, e) + math.dist(e, b) < math.dist(a, b) + 0.005:
                poly = poly[:i + 1] + [e] + poly[i + 1:]
                break
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L < 0.02 or (skip_y is not None and abs(a[1] - skip_y) < 0.02 and abs(b[1] - skip_y) < 0.02):
            continue
        back = abs(b[0] - a[0]) > abs(b[1] - a[1])
        zl = z0
        for p, q, zs in low:            # a shop front stands in this stretch: the wall begins above it
            if all(math.dist(p, e) + math.dist(e, q) < math.dist(p, q) + 0.02 for e in (a, b)):
                zl = zs
        F.f(mat if back or not side else side, [(a[0], a[1], zl), (b[0], b[1], zl), (b[0], b[1], z1), (a[0], a[1], z1)])
        if zl > z0:
            continue
        if windows and back and b[0] < a[0] and L > 2.4 and not FAR:
            k = max(1, int(L / 2.8))
            z = 0.9
            while z + 1.7 < z1:
                for j in range(k):
                    t = (j + 0.5) / k
                    x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    lit = "#ffb060" if rng.random() < 0.3 else "#000000"
                    F.f("#dcdad0", [(x + 0.55, y + 0.03, z), (x - 0.55, y + 0.03, z), (x - 0.55, y + 0.03, z + 1.3), (x + 0.55, y + 0.03, z + 1.3)])
                    F.f((P + "glass", lit), [(x + 0.46, y + 0.05, z + 0.08), (x - 0.46, y + 0.05, z + 0.08), (x - 0.46, y + 0.05, z + 1.22), (x + 0.46, y + 0.05, z + 1.22)])
                z += 2.7
    if cap:
        # ear clipping is not needed: the outlines are fans from one of their corners in nearly every case
        for t in _ears(poly):
            F.f(cap, [(p[0], p[1], z1) for p in t])


def _ears(poly):
    p = [q for i, q in enumerate(poly) if math.dist(q, poly[i - 1]) > 1e-3]
    out = []
    cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    guard = 0
    while len(p) > 3 and guard < 200:
        guard += 1
        for i in range(len(p)):
            a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
            if cr(a, b, c) <= 1e-9:
                if abs(cr(a, b, c)) <= 1e-9:
                    p.pop(i)
                    break
                continue
            if any(cr(a, b, q) >= 0 and cr(b, c, q) >= 0 and cr(c, a, q) >= 0 for q in p if q not in (a, b, c)):
                continue
            out.append((a, b, c))
            p.pop(i)
            break
        else:
            break
    if len(p) == 3:
        out.append(tuple(p))
    return out


def ring_of(F, ring):
    return [F.loc(p) for p in ring]


def main_depth(poly, sb=0.0, most=9.0):
    """How far back the full-width part of an outline runs."""
    deep = max(y for x, y in poly)
    s0 = _span(poly, sb + 0.4)
    if not s0:
        return min(deep, most)
    w0, d = s0[1] - s0[0], sb + 0.4
    best = d
    while d < min(deep, most) - 0.02:
        s = _span(poly, d)
        if not s or s[1] - s[0] < w0 * 0.86:
            break
        best = d
        d += 0.1
    return min(deep, most) if best > min(deep, most) - 0.15 else best


def _roof_depth(poly, sb, D, W):
    """The greatest depth, up to D, at which the walls still follow the straight sides of the roof (within 0.4 m)."""
    s0 = _span(poly, sb + 0.02) or (0, W)
    d = D
    while d > 3.4:
        s1 = _span(poly, d - 0.02) or (0, W)
        side = lambda y: (s0[0] + (s1[0] - s0[0]) * (y - sb) / (d - sb), s0[1] + (s1[1] - s0[1]) * (y - sb) / (d - sb))
        ok = all(side(y)[0] - 0.4 < x < side(y)[1] + 0.4 for x, y in _clip(_clip(poly, d, True), sb, False))
        for t in (0.25, 0.5, 0.75):
            y = sb + (d - sb) * t
            sp = _span(poly, y)
            ok = ok and sp and abs(sp[0] - side(y)[0]) < 0.5 and abs(sp[1] - side(y)[1]) < 0.5
        if ok:
            return d
        d -= 0.1
    return D


def house(ring, front, y0, wall=None, eaves=5.5, ridge=7.8, st=2, roof=None, kind="x", up=(), up2=(), gf=(), shopf=None, sb=0.0,
          head=None, sill="#dedbd0", frame="#ecebe4", plinth=None, quoin=None, stacks=(), stack_mat=None, garden=None,
          depth=None, side=None, gwall=None, dormers=(), parapet=0.0, coping="#d8d4c8", string=None, step=0.12, extra=None, rear=None,
          flat=None, gable_win=None, chop=None, roofring=None, low=()):
    """One building. Returns its Frame.
    up / up2: windows of the first and second floors as (place 0..1, kind in WIN) or (place, "oriel" / "bow", width, options).
    gf: parts of a house's ground floor: ("door", place, colour, options), ("win", place, kind), ("cant" | "square", place, width,
    options). shopf: options of `shop` instead. sb: how far the wall stands back from the mapped line, so bays stay inside it.
    kind: roof "x" ridge along the street, "y" gable to the street, "hip", "flat"; parapet: height of a front parapet.
    garden: (distance in front, wall height, wall material, rail) low front wall with a gap at the door."""
    global REAR
    wall = wall or R()
    side = side or wall
    roof = roof or S()
    cen = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    # a point well inside, square to the street wall
    F = Frame(front[0], front[1], cen, y0)
    REAR = F.dn
    poly = ring_of(F, ring)
    rr = ring_of(F, roofring) if roofring else poly          # a splayed corner does not change the roof's own four corners
    lows = [(F.loc(p), F.loc(q), z) for p, q, z in low]
    D = depth or main_depth(rr, sb)
    if kind != "flat":
        D = _roof_depth(rr, sb, D, F.W)
    main = _clip(_clip(poly, D, True), sb, False)
    back = _clip(poly, D, False) if max(y for x, y in poly) > D + 0.3 else []
    s0, s1 = _span(poly, sb + 0.02) or (0, F.W), _span(rr, D - 0.02) or (0, F.W)
    q0 = (_span(rr, sb + 0.02) or s0) if roofring else s0
    x0, x1 = s0
    w = x1 - x0
    X = lambda t: x0 + w * t
    z_top = eaves + parapet
    _walls(F, main, BASE, eaves, rear or side, sb, side, low=lows)
    if back:
        _walls(F, back, BASE, min(eaves - 0.5, 4.9), rear or side, D, side, low=lows, cap=G("#5c5d5e"))
    if parapet or kind == "flat":
        pass
    # ---- openings
    z1 = shopf.get("top", 3.1) if shopf is not None else 2.95
    fl = z1 if shopf is not None else 2.8
    ops, later = [], []
    for lvl, row in ((0, up), (1, up2)):
        for u in row:
            k = u[1]
            base = fl + lvl * 2.6
            if k in ("oriel", "bow"):
                ww = min(u[2] if len(u) > 2 else 1.9, w - 0.3)
                o = dict(u[3]) if len(u) > 3 else {}
                later.append((bay, X(u[0]), ww, o.pop("d", 0.55), base + 0.35, base + 2.25, o))
                continue
            for dx in ((-0.47, 0.47) if k.startswith("2") else (0,)):
                a = WIN[k.lstrip("2")]
                ww = min(a[0], w * 0.86)
                cx = min(max(X(u[0]) + dx, x0 + ww / 2 + 0.12), x1 - ww / 2 - 0.12)
                o = Op(cx, ww, base + a[2], min(a[1], z_top - 0.25 - base - a[2] - (ww * 0.15 if a[5] else 0)), a[5])
                ops.append((o, a[3], a[4]))
    F.wall(wall, x0, x1, z1, z_top if kind != "y" else eaves, [o[0] for o in ops], y=sb, t=0.13)
    for o, nx, nz in ops:
        lite(o, F, sb, frame, nx, nz, sill, head=head)
    for f, x, ww, d, a, b, o in later:
        f(F, x, ww, d, a, b, o.pop("wall", wall), o.pop("trim", "#ecebe4"), sb, foot=False, win=o.pop("win", (0.45, 1.3)), **o)
    # ---- ground floor
    doors = []
    if shopf is not None:
        shop(F, x0, x1, y=sb, **shopf)
    else:
        g_ops, todo = [], []
        for it in gf:
            opt = dict(it[3]) if len(it) > 3 else {}
            if it[0] == "door":
                ww = opt.get("w", 0.95)
                cx = min(max(X(it[1]), x0 + ww / 2 + 0.15), x1 - ww / 2 - 0.15)
                ar = opt.get("arch", "")
                hh = opt.get("h", 2.1 if ar == "round" else 2.35)
                o = Op(cx, ww, opt.get("up", step), hh - (0.0 if not ar else 0.02), ar)
                g_ops.append(o)
                todo.append(("door", o, it[2], opt))
                doors.append((cx, ww))
            elif it[0] == "win":
                a = WIN[it[2].lstrip("2")]
                for dx in ((-0.47, 0.47) if it[2].startswith("2") else (0,)):
                    ww = min(opt.get("w", a[0]), w * 0.8)
                    cx = min(max(X(it[1]) + dx, x0 + ww / 2 + 0.12), x1 - ww / 2 - 0.12)
                    o = Op(cx, ww, opt.get("z", 0.8), opt.get("h", a[1]), a[5])
                    g_ops.append(o)
                    todo.append(("win", o, a, opt))
            else:
                todo.append((it[0], X(it[1]), min(it[2], w * 0.66), opt))
        F.wall(gwall or wall, x0, x1, -0.9, z1, g_ops, y=sb, t=0.2)
        for t in todo:
            if t[0] == "door":
                o, col, opt = t[1:]
                F.door(o, col, sb + 0.2, glazed=opt.get("glazed", 0.0), light=0.0 if o.arch else max(0.0, o.h - 2.05))
                sc = opt.get("surround")
                if sc and not FAR:
                    if o.arch:
                        F.arch_band(sc, o, 0.2, 0.05, sb)
                    else:
                        F.box(sc, o.x0 - 0.17, o.x0, -0.3, o.z1, 0.06 - sb, sb, "FLR")
                        F.box(sc, o.x1, o.x1 + 0.17, -0.3, o.z1, 0.06 - sb, sb, "FLR")
                        F.box(sc, o.x0 - 0.22, o.x1 + 0.22, o.z1, o.z1 + 0.22, 0.12 - sb, sb)
                if opt.get("porch"):
                    F.f(opt["porch"], [(o.x0 - 0.35, sb - 0.8, o.top + 0.12), (o.x1 + 0.35, sb - 0.8, o.top + 0.12), (o.x1 + 0.35, sb, o.top + 0.6), (o.x0 - 0.35, sb, o.top + 0.6)])
                    F.box("#e6e3da", o.x0 - 0.35, o.x1 + 0.35, o.top + 0.02, o.top + 0.12, 0.8 - sb, sb)
                n = max(1, int(round(o.z0 / 0.17)))
                for i in range(n):
                    zz = o.z0 * (1 - i / n)
                    F.box("#a9a498", o.x0 - 0.12, o.x1 + 0.12, -0.6, zz - 0.01, 0.12 + i * 0.27 - sb, sb + (0.18 if i == 0 else 0), "FLRT")
            elif t[0] == "win":
                lite(t[1], F, sb, frame, t[2][3], t[2][4], sill, 0.13, head)
            else:
                x, ww, opt = t[1:]
                two = opt.pop("two", False)
                zt = opt.pop("top", 5.0 if two else 2.75)
                win = opt.pop("win", [(0.75, 1.6), (3.35, 1.5)] if two else (0.75, 1.6))
                bay(F, x, ww, opt.pop("d", 0.55), 0, zt, opt.pop("wall", wall), opt.pop("trim", sill), sb, t[0] == "square", win=win, **opt)
    # ---- dressings
    if plinth and shopf is None:
        F.box(plinth, x0, x1, -0.9, 0.35, 0.03 - sb, sb, "FT", always=True)
    if string:
        F.box(string, x0, x1, z1 - 0.08, z1 + 0.1, 0.06 - sb, sb, "FTB", always=True)
    if quoin:
        ends = quoin[1] if isinstance(quoin, tuple) else "LR"
        qc = quoin[0] if isinstance(quoin, tuple) else quoin
        zq = z1 if shopf is not None else 0.1
        if "L" in ends:
            Fq(F, qc, x0, zq, z_top - 0.1, 1, sb)
        if "R" in ends:
            Fq(F, qc, x1, zq, z_top - 0.1, -1, sb)
    # ---- roof
    gm = lambda x, y: (F.game(x, y, 0)[0], F.game(x, y, 0)[2])
    quad = [gm(q0[0], sb), gm(q0[1], sb), gm(s1[1], D), gm(s1[0], D)]
    rise = max(0.9, ridge - eaves)
    F.D, F.rise = D, rise
    if kind == "flat":
        n = len(main)
        for t in _ears(main if sum(main[i][0] * main[(i + 1) % n][1] - main[(i + 1) % n][0] * main[i][1] for i in range(n)) > 0 else main[::-1]):
            F.f(flat or G("#6b6c6c"), [(p[0], p[1], eaves) for p in t])
        F.box(coping, x0, x1, z_top - 0.12, z_top + 0.05, 0.08 - sb, sb + 0.25, "FKLRTB", always=True)
        if parapet:
            F.rect(side, x0, x1, eaves, z_top, sb)
    elif kind == "y":
        roofq(roof, wall, quad, y0 + eaves, rise, "y", 0.15)
    else:
        roofq(roof, side, quad, y0 + eaves, rise, kind if kind in ("hip", "mansard") else "x", 0.02 if parapet else 0.18, chop=chop)
        if parapet:
            F.box(coping, x0, x1, z_top - 0.12, z_top + 0.04, 0.09 - sb, sb + 0.22, "FKLRTB", always=True)
        else:
            F.box("#2b2d30", x0, x1, eaves - 0.17, eaves - 0.05, 0.17 - sb, sb - 0.04, "FTB")
    for t in dormers:
        dx = X(t) if not isinstance(t, tuple) else X(t[0])
        F.dormer(dx, sb + 1.0, eaves + rise * 0.18, 1.35, 1.35, roof=roof)
    for a in stacks:
        ins = min((D - sb) / 2, w / 2 - 0.5) if kind == "hip" else 0.32        # a hipped roof is low at its ends
        m0, m1 = (x0 + s1[0]) / 2, (x1 + s1[1]) / 2          # on skewed plots the ridge lies to one side of the front
        ins = min(ins, (m1 - m0) / 2)
        xs = {"L": m0 + ins, "R": m1 - ins}.get(a, None)
        xs = m0 + (m1 - m0) * a if xs is None else xs
        F.chimney(stack_mat or B("#7d5140"), xs, sb + (D - sb) / 2, eaves + rise * 0.55, eaves + rise + 0.95, 0.52, 1.15, 3)
    if garden:
        fence(F, x0, x1, garden, doors)
    if extra:
        extra(F, x0, x1, z1, eaves, sb)
    return F


def Fq(F, mat, x, z0, z1, side, y):
    if FAR:
        return
    i, z = 0, z0
    while z + 0.3 <= z1:
        w = 0.42 if i % 2 == 0 else 0.26
        a, b = min(x, x + side * w), max(x, x + side * w)
        F.box(mat, a, b, z, z + 0.27, 0.035 - y, y, "FLR")
        z += 0.3
        i += 1


def roofq(*a, **k):
    return roof(*a, **k)


FENCES = []      # what is solid of the garden walls and fences of this group: [bottom, top, x, z, x, z, ...], for the "walls" of the .gd table


def solid_line(F, pts, top):
    """Stands along these points (x, y) of the frame, for collision."""
    if not FAR:
        FENCES.append([round(F.y0 - 1.6, 2), round(F.y0 + top, 2)] + [round(v, 2) for x, y in pts for v in F.game(x, y, 0)[::2]])


def solid_box(F, a, b, out, inn, top):
    """All round a wall that reaches from y = -out back to y = inn; the .gd closes its top."""
    solid_line(F, ((a, -out), (b, -out), (b, inn), (a, inn), (a, -out)), top)


def fence(F, x0, x1, g, doors=()):
    """The low front wall (distance in front, height, material, rail) with a gap before each door and returns to the house."""
    if FAR:
        return
    d, h, mat = g[0], g[1], g[2]
    rail = g[3] if len(g) > 3 else None
    xs = [x0 + 0.02]
    for cx, w in sorted(doors):
        xs += [max(x0, cx - w / 2 - 0.12), min(x1, cx + w / 2 + 0.12)]
    xs.append(x1 - 0.02)
    for a, b in zip(xs[::2], xs[1::2]):
        if b - a < 0.25:
            continue
        F.box(mat, a, b, -0.7, h, d, -d + 0.14, "FKLR")
        F.box("#b8b2a4" if not rail else mat, a - 0.02, b + 0.02, h, h + 0.05, d + 0.03, -d + 0.17, "FKLRT")
        if d > 0.1:                          # else it stands in the house's own solid outline
            # a strip too narrow to stand in is filled as high as the wall, or who jumps over is stuck there for good
            solid_box(F, a, b, d, -d + 0.14 if d > 0.9 else 0, h + (0.58 if rail else 0.05))
        if rail:
            F.box(rail, a, b, h + 0.5, h + 0.54, d - 0.05, -d + 0.09, "FKTB")
            n = max(1, int((b - a) / 0.16))
            for i in range(n + 1):
                x = a + 0.03 + (b - a - 0.06) * i / n
                F.box(rail, x - 0.011, x + 0.011, h + 0.03, h + 0.58, d - 0.06, -d + 0.08, "FKLR")


# -------------------------------------------------------------------------------- .glb

def write(path, name="group"):
    """The faces collected since reset(), as one mesh with a surface per material and vertex colours."""
    by = {}
    for f, m, c in zip(_F, _M, _C):
        v = [_V[i] for i in f]
        # Newell normal, good for any flat outline
        n = [0.0, 0.0, 0.0]
        for a, b in zip(v, v[1:] + v[:1]):
            n[0] += (a[1] - b[1]) * (a[2] + b[2])
            n[1] += (a[2] - b[2]) * (a[0] + b[0])
            n[2] += (a[0] - b[0]) * (a[1] + b[1])
        L = math.sqrt(sum(q * q for q in n))
        if L < 1e-9:
            continue
        s = by.setdefault(m, ([], [], [], []))
        k = len(s[0])
        for q in v:
            s[0].append((q[0], q[2], -q[1]))
            s[1].append((n[0] / L, n[2] / L, -n[1] / L))
            s[2].append(tuple(int(max(0.0, min(1.0, w)) * 65535 + 0.5) for w in c))
        for i in range(1, len(v) - 1):
            s[3].extend((k, k + i, k + i + 1))
    names = {i: k for k, i in _mats.items()}
    buf, views, acc, prims, mats = bytearray(), [], [], [], []

    def add(data, target, **a):
        while len(buf) % 4:
            buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(data), "target": target})
        buf.extend(data)
        acc.append({"bufferView": len(views) - 1, **a})
        return len(acc) - 1

    for m in sorted(by, key=lambda i: names[i]):
        p, nn, col, idx = by[m]
        fl = lambda r: struct.pack("<%df" % (len(r) * 3), *[w for q in r for w in q])
        a = add(fl(p), 34962, componentType=5126, count=len(p), type="VEC3", min=[min(q[i] for q in p) for i in range(3)], max=[max(q[i] for q in p) for i in range(3)])
        b = add(fl(nn), 34962, componentType=5126, count=len(p), type="VEC3")
        c = add(struct.pack("<%dH" % (len(p) * 4), *[w for q in col for w in q]), 34962, componentType=5123, normalized=True, count=len(p), type="VEC4")
        i = add(struct.pack("<%dI" % len(idx), *idx), 34963, componentType=5125, count=len(idx), type="SCALAR")
        prims.append({"attributes": {"POSITION": a, "NORMAL": b, "COLOR_0": c}, "indices": i, "material": len(mats)})
        mats.append({"name": names[m], "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.9}})
    js = json.dumps({"asset": {"version": "2.0", "generator": "lm_sv_canterbury_mid_types.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": name}], "meshes": [{"name": name, "primitives": prims}], "materials": mats,
        "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    while len(buf) % 4:
        buf.append(0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))
    return tris(), len(prims)
