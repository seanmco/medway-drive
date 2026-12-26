# Street-front kit for the middle of Rochester High Street (tools/blender/lm_roch_b.py).
#
# Everything is written into one face list per model instead of one Blender object per box, so a whole row of
# fronts exports as a handful of surfaces: one surface per SURFACE (brick, plaster, stone, paint ...), with the
# colour of each part held in the vertex colours. scripts/lm_roch_b.gd gives each surface its game material.
#
# A front is drawn in its own frame: u runs along the wall from left to right as seen from the street, o is the
# distance out from the mapped wall line (negative = into the building), z is the game's absolute height.
import bpy, bmesh, math, os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")

# surface -> (mean colour of its photo texture, the material's own albedo in lm_roch_b.gd)
SURF = {
    "rb_paint": (None, 1.0),
    "rb_brick": ("#856a54", 1.3),
    "rb_stock": ("#ab9873", 1.2),
    "rb_plaster": ("#d7d3d0", 1.25),
    "rb_stone": ("#d7d3d0", 1.25),
    "rb_tile": ("#91502b", 1.3),
    "rb_slate": ("#595f66", 1.3),
    "rb_board": ("#dcdcd8", 1.15),
    "rb_glass": (None, 1.0),
    "rb_shop": (None, 1.0),
}


def _hex(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _lin(x):
    return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4


def _unlin(x):
    return x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055


def tint(surf, col):
    """Vertex colour (sRGB-coded) that makes `surf`'s photo average out at `col`."""
    mean, alb = SURF[surf]
    c = _hex(col)
    if mean is None:
        return c
    m = _hex(mean)
    return tuple(min(1.0, max(0.0, _unlin(_lin(c[i]) / max(_lin(m[i]) * _lin(alb), 1e-4)))) for i in range(3))


class Mesh:
    """Face list: every face has its own corners, a surface and a colour."""

    def __init__(self, far=False):
        self.far = far
        self.f = []          # (points, surface, colour, uvs)
        self.win = 0
        self.frame((0, 0), (1, 0))

    # ------------------------------------------------------------------------------------------- frame
    def frame(self, left, right):
        """Work on the wall from `left` to `right` (game x, z), as seen from the street."""
        self.L = math.hypot(right[0] - left[0], right[1] - left[1])
        self.a = left
        self.r = ((right[0] - left[0]) / self.L, (right[1] - left[1]) / self.L)
        # into the building: a quarter turn to the left of "right", seen from above with z pointing south
        self.i = (self.r[1], -self.r[0])

    def w(self, u, o, z):
        """Local (u, o, z) to Blender (x, -game z, height)."""
        x = self.a[0] + self.r[0] * u - self.i[0] * o
        y = self.a[1] + self.r[1] * u - self.i[1] * o
        return (x, -y, z)

    def loc(self, p):
        """A game point (x, z) as local (u, o)."""
        dx, dz = p[0] - self.a[0], p[1] - self.a[1]
        return (dx * self.r[0] + dz * self.r[1], -(dx * self.i[0] + dz * self.i[1]))

    # ------------------------------------------------------------------------------------------- faces
    def face(self, pts, surf, col, uvs=None):
        if self.far and surf not in ("rb_paint", "rb_glass"):
            surf = "rb_glass" if surf == "rb_shop" else "rb_paint"
        self.f.append(([self.w(*p) for p in pts], surf, tint(surf, col), uvs))

    def fq(self, surf, col, u0, u1, z0, z1, o, uvs=None):
        """A flat panel facing the street."""
        self.face([(u0, o, z0), (u1, o, z0), (u1, o, z1), (u0, o, z1)], surf, col, uvs)

    def box(self, surf, col, u0, u1, o0, o1, z0, z1, f="FLRTD"):
        """Box from o0 (back) to o1 (front). f: Front Left Right Top Down bacK."""
        if u1 < u0:
            u0, u1 = u1, u0
        if "F" in f:
            self.fq(surf, col, u0, u1, z0, z1, o1)
        if "K" in f:
            self.face([(u1, o0, z0), (u0, o0, z0), (u0, o0, z1), (u1, o0, z1)], surf, col)
        if "L" in f:
            self.face([(u0, o0, z0), (u0, o1, z0), (u0, o1, z1), (u0, o0, z1)], surf, col)
        if "R" in f:
            self.face([(u1, o1, z0), (u1, o0, z0), (u1, o0, z1), (u1, o1, z1)], surf, col)
        if "T" in f:
            self.face([(u0, o1, z1), (u1, o1, z1), (u1, o0, z1), (u0, o0, z1)], surf, col)
        if "D" in f:
            self.face([(u0, o0, z0), (u1, o0, z0), (u1, o1, z0), (u0, o1, z0)], surf, col)

    def plate(self, surf, col, pts, o0, o1, sides=True):
        """An outline of (u, z) points (anticlockwise seen from the street), facing it at o1, sides back to o0."""
        self.face([(u, o1, z) for u, z in pts], surf, col)
        if sides and not self.far:
            n = len(pts)
            for k in range(n):
                p, q = pts[k], pts[(k + 1) % n]
                self.face([(q[0], o1, q[1]), (p[0], o1, p[1]), (p[0], o0, p[1]), (q[0], o0, q[1])], surf, col)

    def bar(self, surf, col, p, q, t, o0, o1):
        """A straight member in the wall plane from p to q ((u, z) of its middle line), t thick."""
        dx, dz = q[0] - p[0], q[1] - p[1]
        n = math.hypot(dx, dz)
        nx, nz = -dz / n * t / 2, dx / n * t / 2
        c = [(p[0] - nx, p[1] - nz), (q[0] - nx, q[1] - nz), (q[0] + nx, q[1] + nz), (p[0] + nx, p[1] + nz)]
        self.face([(u, o1, z) for u, z in c], surf, col)
        if not self.far:
            for a, b in ((c[0], c[1]), (c[2], c[3])):
                self.face([(b[0], o1, b[1]), (a[0], o1, a[1]), (a[0], o0, a[1]), (b[0], o0, b[1])], surf, col)

    def tube(self, surf, col, a, b, r0, r1=None, n=8, caps=False):
        """Round member between two local (u, o, z) points."""
        r1 = r0 if r1 is None else r1
        d = [b[k] - a[k] for k in range(3)]
        L = math.sqrt(sum(x * x for x in d))
        d = [x / L for x in d]
        ref = (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)
        # local axes are (u, o, z): left-handed as written, so faces are wound for that
        e = (d[1] * ref[2] - d[2] * ref[1], d[2] * ref[0] - d[0] * ref[2], d[0] * ref[1] - d[1] * ref[0])
        m = math.sqrt(sum(x * x for x in e))
        e = [x / m for x in e]
        g = (d[1] * e[2] - d[2] * e[1], d[2] * e[0] - d[0] * e[2], d[0] * e[1] - d[1] * e[0])
        ring = []
        for k in range(n):
            t = 2 * math.pi * k / n
            ring.append([e[j] * math.cos(t) + g[j] * math.sin(t) for j in range(3)])
        A = [tuple(a[j] + v[j] * r0 for j in range(3)) for v in ring]
        B = [tuple(b[j] + v[j] * r1 for j in range(3)) for v in ring]
        for k in range(n):
            j = (k + 1) % n
            if r1 < 1e-4:
                self.face([A[j], A[k], b], surf, col)
            elif r0 < 1e-4:
                self.face([a, B[k], B[j]], surf, col)
            else:
                self.face([A[j], A[k], B[k], B[j]], surf, col)
        if caps:
            if r1 > 1e-4:
                self.face(list(reversed(B)), surf, col)
            if r0 > 1e-4:
                self.face(A, surf, col)

    def cyl(self, surf, col, u, o, z0, z1, r0, r1=None, n=8, caps=False):
        self.tube(surf, col, (u, o, z0), (u, o, z1), r0, r1, n, caps)

    def prism(self, surf, col, ring, z0, z1, top=("rb_paint", "#55565a"), skip=()):
        """Upright walls on a local (u, o) outline with a flat top; `skip` leaves out edges by number."""
        n = len(ring)
        area = sum(ring[k][0] * ring[(k + 1) % n][1] - ring[(k + 1) % n][0] * ring[k][1] for k in range(n))
        order = list(range(n)) if area < 0 else list(range(n - 1, -1, -1))
        r = [ring[k] for k in order]             # now clockwise in (u, o), which is anticlockwise from above
        for k in range(n):
            p, q = r[k], r[(k + 1) % n]
            e = order[k] if area < 0 else order[(k + 1) % n]
            if e in skip:
                continue
            self.face([(p[0], p[1], z0), (q[0], q[1], z0), (q[0], q[1], z1), (p[0], p[1], z1)], surf, col)
        if top:
            self.face([(p[0], p[1], z1) for p in r], top[0], top[1])

    # ------------------------------------------------------------------------------------------- roofs
    def roof_u(self, surf, col, u0, u1, o0, o1, z, rise, end=None, over=0.25, hip=0.0):
        """Pitched roof with its ridge along the street, from o1 (front eave) back to o0. `end`: (surface, colour)
        of the gable walls. hip: the ridge is pulled in this far at both ends."""
        om = (o0 + o1) / 2
        k = rise / (o1 - om)
        zf = z - over * k
        a, b = u0 + hip, u1 - hip
        self.face([(u0, o1 + over, zf), (u1, o1 + over, zf), (b, om, z + rise), (a, om, z + rise)], surf, col)
        self.face([(u1, o0 - over, zf), (u0, o0 - over, zf), (a, om, z + rise), (b, om, z + rise)], surf, col)
        if hip > 0:
            self.face([(u0, o0 - over, zf), (u0, o1 + over, zf), (a, om, z + rise)], surf, col)
            self.face([(u1, o1 + over, zf), (u1, o0 - over, zf), (b, om, z + rise)], surf, col)
        elif end:
            self.face([(u0, o0, z), (u0, o1, z), (u0, om, z + rise)], *end)
            self.face([(u1, o1, z), (u1, o0, z), (u1, om, z + rise)], *end)

    def roof_o(self, surf, col, u0, u1, o0, o1, z, rise, over=0.2, back=None):
        """Pitched roof with its gable to the street: ridge from o1 (front) back to o0."""
        um = (u0 + u1) / 2
        k = rise / (um - u0)
        ze = z - over * k
        self.face([(u0 - over, o0, ze), (u0 - over, o1, ze), (um, o1, z + rise), (um, o0, z + rise)], surf, col)
        self.face([(u1 + over, o1, ze), (u1 + over, o0, ze), (um, o0, z + rise), (um, o1, z + rise)], surf, col)
        # underside, seen from the pavement under the overhang
        if not self.far:
            self.face([(u0 - over, o1, ze), (u0, o1, z), (um, o1, z + rise)], surf, col)
            self.face([(u1, o1, z), (u1 + over, o1, ze), (um, o1, z + rise)], surf, col)
        if back:
            self.face([(u1, o0, z), (u0, o0, z), (um, o0, z + rise)], *back)

    def chimney(self, u, o, z0, z1, w=0.9, d=0.6, col="#6d4a3a", pots=3):
        self.box("rb_brick", col, u - w / 2, u + w / 2, o - d / 2, o + d / 2, z0, z1, "FLRTK")
        if self.far:
            return
        self.box("rb_brick", col, u - w / 2 - 0.07, u + w / 2 + 0.07, o - d / 2 - 0.07, o + d / 2 + 0.07, z1 - 0.3, z1 - 0.12, "FLRTDK")
        for k in range(pots):
            self.cyl("rb_paint", "#a4583c", u - w / 2 + w * (k + 0.5) / pots, o, z1, z1 + 0.45, 0.13, 0.1, 6)

    # ----------------------------------------------------------------------------------- walls and windows
    def wall(self, surf, col, u0, u1, z0, z1, wins=(), o=0.0, rev=0.13, ends=True, thick=0.35, lintel=None):
        """A wall panel with real openings. wins: dicts with u (middle), z (sill), w, h and options: arch (rise of
        a curved head), kind ("sash", "lead", "case", None = left open), frame, sill, nx, nz, lit."""
        if self.far:
            self.fq(surf, col, u0, u1, z0, z1, o)
            for x in wins:
                fr = x.get("frame", "#ece9e0")
                if x.get("kind", "sash") is None:
                    continue
                a, b, c, d = x["u"] - x["w"] / 2, x["u"] + x["w"] / 2, x["z"], x["z"] + x["h"]
                self.fq("rb_paint", fr, a - 0.04, b + 0.04, c - 0.08, d + 0.04, o + 0.02)
                self.glass(a + 0.07, b - 0.07, c + 0.05, (c + d) / 2 - 0.03, o + 0.04)
                self.glass(a + 0.07, b - 0.07, (c + d) / 2 + 0.03, d - 0.07, o + 0.04, False)
        else:
            op = [(x["u"] - x["w"] / 2, x["u"] + x["w"] / 2, x["z"], x["z"] + x["h"]) for x in wins]
            zs = sorted({z0, z1, *[p[2] for p in op], *[p[3] for p in op]})
            for za, zb in zip(zs, zs[1:]):
                if zb - za < 1e-4:
                    continue
                gaps = sorted((p[0], p[1]) for p in op if p[2] <= za + 1e-5 and p[3] >= zb - 1e-5)
                x = u0
                for a, b in gaps:
                    if a - x > 1e-4:
                        self.fq(surf, col, x, a, za, zb, o)
                    x = b
                if u1 - x > 1e-4:
                    self.fq(surf, col, x, u1, za, zb, o)
            for x, (a, b, c, d) in zip(wins, op):
                r = x.get("rev", rev)
                rs, rc = x.get("reveal", (surf, col))
                self.face([(a, o, c), (a, o - r, c), (a, o - r, d), (a, o, d)], rs, rc)
                self.face([(b, o - r, c), (b, o, c), (b, o, d), (b, o - r, d)], rs, rc)
                self.face([(a, o - r, c), (a, o, c), (b, o, c), (b, o - r, c)], rs, rc)
                self.face([(a, o, d), (a, o - r, d), (b, o - r, d), (b, o, d)], rs, rc)
                ar = x.get("arch", 0)
                if ar:
                    m, hw = (a + b) / 2, (b - a) / 2
                    n = 6
                    for sg in (-1, 1):
                        pts = [(m + sg * hw * math.cos(math.pi / 2 * k / n), d - ar + ar * math.sin(math.pi / 2 * k / n)) for k in range(n + 1)]
                        pts.append((m + sg * hw, d))
                        self.face([(p[0], o, p[1]) for p in pts][::-sg], surf, col)
                self.sash(x, a, b, c, d, o - r)
                if lintel:
                    self.fq(lintel[0], lintel[1], a - 0.12, b + 0.12, d + (0 if not ar else 0.02), d + 0.3, o + 0.006)
                if x.get("sill", "#e4ddcc"):
                    self.box("rb_paint", x.get("sill", "#e4ddcc"), a - 0.1, b + 0.1, o - r, o + 0.09, c - 0.11, c, "FLRTD")
        if ends:
            self.face([(u0, o - thick, z0), (u0, o, z0), (u0, o, z1), (u0, o - thick, z1)], surf, col)
            self.face([(u1, o, z0), (u1, o - thick, z0), (u1, o - thick, z1), (u1, o, z1)], surf, col)

    def glass(self, u0, u1, z0, z1, o, new=True, surf="rb_glass"):
        """A pane; its UV carries the window's own number (for the night lights) and the place in the pane."""
        if new:
            self.win += 1
        k = float(self.win)
        self.fq(surf, "#000000", u0, u1, z0, z1, o, [(k + 0.02, 0.0), (k + 0.98, 0.0), (k + 0.98, 1.0), (k + 0.02, 1.0)])

    def sash(self, x, a, b, c, d, o):
        kind = x.get("kind", "sash")
        if kind is None:
            return
        fr = x.get("frame", "#ece9e0")
        P = "rb_paint"
        self.glass(a, b, c, d, o)
        t = x.get("ft", 0.07)
        self.box(P, fr, a, a + t, o, o + 0.05, c, d, "FR")
        self.box(P, fr, b - t, b, o, o + 0.05, c, d, "FL")
        self.box(P, fr, a, b, o, o + 0.05, c, c + t, "FT")
        self.box(P, fr, a, b, o, o + 0.05, d - t, d, "FD")
        nx, nz = x.get("nx", 2), x.get("nz", 2)
        if kind == "sash":
            m = (c + d) / 2
            self.box(P, fr, a, b, o, o + 0.06, m - 0.03, m + 0.03, "FTD")
            for k in range(1, nx + 1):
                q = a + (b - a) * k / (nx + 1)
                self.fq(P, fr, q - 0.014, q + 0.014, c, d, o + 0.02)
            for za, zb in ((c, m), (m, d)):
                for k in range(1, nz):
                    q = za + (zb - za) * k / nz
                    self.fq(P, fr, a, b, q - 0.014, q + 0.014, o + 0.02)
        elif kind == "case":                      # mullions and one transom, thicker bars
            for k in range(1, nx + 1):
                q = a + (b - a) * k / (nx + 1)
                self.box(P, fr, q - 0.035, q + 0.035, o, o + 0.05, c, d, "FLR")
            if nz > 1:
                q = c + (d - c) * 0.66
                self.box(P, fr, a, b, o, o + 0.045, q - 0.03, q + 0.03, "FTD")
        elif kind == "lead":                      # small diamond quarries in lead
            for k in range(1, nx + 1):
                q = a + (b - a) * k / (nx + 1)
                self.box(P, fr, q - 0.035, q + 0.035, o, o + 0.05, c, d, "FLR")
            step, W, H = 0.3, b - a, d - c
            for sg in (-1, 1):
                s = -H + step * 0.5
                while s < W:
                    # the line u = s + t, z = t, cut to the pane
                    t0, t1 = max(0.0, -s), min(H, W - s)
                    if t1 - t0 > 0.05:
                        p = (s + t0, t0)
                        q = (s + t1, t1)
                        if sg < 0:
                            p, q = (W - p[0], p[1]), (W - q[0], q[1])
                        self.line("#5b5f60", (a + p[0], c + p[1]), (a + q[0], c + q[1]), 0.016, o + 0.012)
                    s += step

    def line(self, col, p, q, t, o, surf="rb_paint"):
        """A flat stripe (two triangles) in the wall plane."""
        dx, dz = q[0] - p[0], q[1] - p[1]
        n = math.hypot(dx, dz)
        nx, nz = -dz / n * t / 2, dx / n * t / 2
        self.face([(p[0] - nx, o, p[1] - nz), (q[0] - nx, o, q[1] - nz), (q[0] + nx, o, q[1] + nz), (p[0] + nx, o, p[1] + nz)], surf, col)

    def dentils(self, col, u0, u1, step, w, h, o0, o1, z, surf="rb_paint"):
        """Small blocks under a cornice."""
        if self.far:
            return
        n = max(1, int((u1 - u0) / step))
        for k in range(n):
            c = u0 + (u1 - u0) * (k + 0.5) / n
            self.box(surf, col, c - w / 2, c + w / 2, o0, o1, z, z + h, "FLRD")

    # ------------------------------------------------------------------------------------------- shopfronts
    def shop(self, u0, u1, z0, z1, col, layout, fascia=0.6, o=0.0, rec=0.12, text=None, tcol="#e9e2c8", stall=0.55, pil=0.22,
             pcol=None, fcol=None, cornice=0.12, transom=0.62, tcolr=None, th=0.3, scol=None):
        """A painted timber shopfront from z0 (pavement) to z1 (top of the cornice).
        layout: list of [kind, width share], kind: "w" plain glass, "w3" glass with small panes at the top and two
        mullions, "a" arched panes, "d" shop door, "p" painted private door."""
        P = "rb_paint"
        pcol, fcol, scol = pcol or col, fcol or col, scol or col
        zf = z1 - cornice - fascia
        if self.far:
            self.fq(P, fcol, u0, u1, zf, z1, o + 0.12)
            self.glass(u0, u1, z0 + stall, zf, o + 0.02, True, "rb_shop")
            self.fq(P, scol, u0, u1, z0 - 0.5, z0 + stall, o + 0.05)
            for a in (u0, u1 - pil):
                self.fq(P, pcol, a, a + pil, z0 - 0.5, zf, o + 0.06)
            return
        # fascia, cornice and end pilasters with little consoles
        self.box(P, fcol, u0, u1, o - 0.2, o + 0.12, zf, z1 - cornice, "FLRD")
        self.box(P, pcol, u0 - 0.04, u1 + 0.04, o - 0.2, o + 0.27, z1 - cornice, z1, "FLRTD")
        for a in (u0, u1 - pil):
            self.box(P, pcol, a, a + pil, o - 0.2, o + 0.1, z0 - 0.5, zf, "FLR")
            self.box(P, pcol, a - 0.02, a + pil + 0.02, o, o + 0.13, z0 - 0.5, z0 + 0.25, "FLRT")
            self.box(P, pcol, a - 0.02, a + pil + 0.02, o, o + 0.2, zf - 0.12, z1 - cornice, "FLRD")
        x, tot = u0 + pil, sum(q[1] for q in layout)
        W = u1 - u0 - 2 * pil
        g = o - rec
        for kind, share in layout:
            a, b = x, x + W * share / tot
            x = b
            fr = tcolr or pcol
            if kind == "d" or kind == "p":
                gd = g - (0.35 if kind == "d" else 0.0)
                if kind == "d":                  # shop door stands back in a small lobby
                    self.face([(a, g, z0), (a, gd, z0), (a, gd, zf), (a, g, zf)], P, fr)
                    self.face([(b, gd, z0), (b, g, z0), (b, g, zf), (b, gd, zf)], P, fr)
                    self.face([(a, g, zf), (a, gd, zf), (b, gd, zf), (b, g, zf)], P, fr)
                    self.fq(P, fr, a, b, z0 - 0.5, zf, gd)
                    self.glass(a + 0.16, b - 0.16, z0 + 0.75, z0 + 2.0, gd + 0.02, True, "rb_shop")
                    self.box(P, fr, a, b, gd, gd + 0.05, z0 + 2.08, z0 + 2.18, "FTD")
                    self.glass(a + 0.1, b - 0.1, z0 + 2.22, zf - 0.08, gd + 0.02, False, "rb_shop")
                    self.fq(P, "#c6a24a", b - 0.2, b - 0.15, z0 + 0.95, z0 + 1.2, gd + 0.04)
                else:
                    self.fq(P, fr, a, b, z0 - 0.5, zf, gd)
                    for za, zb in ((z0 + 0.2, z0 + 0.85), (z0 + 1.0, z0 + 1.9)):
                        for ua, ub in ((a + 0.12, (a + b) / 2 - 0.05), ((a + b) / 2 + 0.05, b - 0.12)):
                            self.line(_dark(fr), ((ua + ub) / 2, za), ((ua + ub) / 2, zb), ub - ua, gd + 0.015)
                    self.glass(a + 0.1, b - 0.1, z0 + 2.12, zf - 0.08, gd + 0.02, True, "rb_shop")
                    self.box(P, fr, a, b, gd, gd + 0.05, z0 + 2.0, z0 + 2.1, "FTD")
                self.box(P, fr, a - 0.04, a + 0.04, gd, o + 0.03, z0 - 0.5, zf, "FLR")
                self.box(P, fr, b - 0.04, b + 0.04, gd, o + 0.03, z0 - 0.5, zf, "FLR")
                continue
            zs = z0 + stall
            self.box(P, scol, a, b, g, o + 0.04, z0 - 0.5, zs, "FT")
            self.fq(P, _dark(scol), a + 0.12, b - 0.12, z0 + 0.12, zs - 0.12, o + 0.045)
            self.box(P, fr, a, b, g, o + 0.08, zs - 0.03, zs + 0.05, "FTD")
            self.glass(a, b, zs, zf, g, True, "rb_shop")
            self.box(P, fr, a, a + 0.06, g, o + 0.02, zs, zf, "FR")
            self.box(P, fr, b - 0.06, b, g, o + 0.02, zs, zf, "FL")
            zt = zf - transom
            if kind == "w":
                n = max(1, int(round((b - a) / 1.3)))
                for k in range(1, n):
                    q = a + (b - a) * k / n
                    self.box(P, fr, q - 0.035, q + 0.035, g, o, zs, zf, "FLR")
                if transom > 0.05:
                    self.box(P, fr, a, b, g, g + 0.07, zt - 0.03, zt + 0.03, "FTD")
            elif kind == "w3":
                for k in range(1, 3):
                    q = a + (b - a) * k / 3
                    self.box(P, fr, q - 0.03, q + 0.03, g, o, zs, zf, "FLR")
                self.box(P, fr, a, b, g, g + 0.07, zt - 0.03, zt + 0.03, "FTD")
                n = int((b - a) / 0.3)
                for k in range(1, n):
                    q = a + (b - a) * k / n
                    self.fq(P, fr, q - 0.012, q + 0.012, zt, zf, g + 0.02)
                self.fq(P, fr, a, b, (zt + zf) / 2 - 0.012, (zt + zf) / 2 + 0.012, g + 0.02)
            elif kind == "a":
                n = max(1, int(round((b - a) / 1.15)))
                for k in range(n):
                    ua, ub = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
                    m, hw, rr = (ua + ub) / 2, (ub - ua) / 2, min(0.45, (ub - ua) / 2)
                    for sg in (-1, 1):
                        pts = [(m + sg * hw * math.cos(math.pi / 2 * j / 4), zf - 0.04 - rr + rr * math.sin(math.pi / 2 * j / 4)) for j in range(5)]
                        pts.append((m + sg * hw, zf))
                        pts.insert(5, (m, zf))
                        self.face([(p[0], g + 0.03, p[1]) for p in pts][::-sg], P, fr)
                    if k:
                        self.box(P, fr, ua - 0.05, ua + 0.05, g, o, zs, zf, "FLR")
        if text:
            self.text(text, (u0 + u1) / 2, zf + fascia / 2, th, o + 0.125, tcol, (u1 - u0) - 2 * pil - 0.2)

    # ------------------------------------------------------------------------------------------- lettering
    _cache = {}

    def _glyphs(self, s, extrude=0.0, res=2):
        key = (s, extrude, res)
        if key not in Mesh._cache:
            cu = bpy.data.curves.new("t", "FONT")
            cu.body = s
            cu.size = 1.0
            cu.resolution_u = res
            cu.extrude = extrude
            cu.fill_mode = "FRONT"
            ob = bpy.data.objects.new("t", cu)
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.update()
            me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            polys = [[tuple(me.vertices[k].co) for k in p.vertices] for p in me.polygons if p.area > 1e-7]
            bpy.data.objects.remove(ob, do_unlink=True)
            xs = [v[0] for p in polys for v in p]
            ys = [v[1] for p in polys for v in p]
            Mesh._cache[key] = (polys, min(xs), max(xs), min(ys), max(ys))
        return Mesh._cache[key]

    def text(self, s, u, z, h, o, col, wmax=99.0, extrude=0.0, turn=0.0, side=None):
        """Lettering h high, centred on (u, z), facing the street. turn: radians anticlockwise. side: ("L"/"R", o)
        lays it on a board standing square to the wall instead, facing left or right, centred `o` out."""
        if self.far:
            return
        polys, x0, x1, y0, y1 = self._glyphs(s, extrude)
        k = h / (y1 - y0)
        kx = min(k, wmax / (x1 - x0))
        ct, st = math.cos(turn), math.sin(turn)
        for p in polys:
            pts = []
            for v in p:
                a, b = (v[0] - (x0 + x1) / 2) * kx, (v[1] - (y0 + y1) / 2) * k
                a, b = a * ct - b * st, a * st + b * ct
                if side is None:
                    pts.append((u + a, o + v[2] * k, z + b))
                elif side == "L":
                    pts.append((u, o + a, z + b))
                else:
                    pts.append((u, o - a, z + b))
            # front faces come out facing +z of the text, which is the street
            self.face(pts, "rb_paint", col)

    def hang(self, u, z, w, h, col, text=None, tcol="#d8b25a", arm=None, oval=False, edge="#141414", th=0.16):
        """A board hanging square to the wall on an iron arm, its middle at height z."""
        P = "rb_paint"
        arm = arm or w + 0.35
        if self.far:
            return
        self.box(P, edge, u - 0.02, u + 0.02, 0, arm, z + h / 2 + 0.12, z + h / 2 + 0.16, "FLRTD")
        c = arm - w / 2 - 0.08
        for q in (c - w * 0.35, c + w * 0.35):
            self.box(P, edge, u - 0.012, u + 0.012, q - 0.012, q + 0.012, z + h / 2 - 0.02, z + h / 2 + 0.13, "LR")
        for sg in (-1, 1):
            if oval:
                pts = [(c + w / 2 * math.cos(2 * math.pi * k / 16), z + h / 2 * math.sin(2 * math.pi * k / 16)) for k in range(16)]
                q = [(u + sg * 0.03, a, b) for a, b in pts]
                self.face(q if sg < 0 else q[::-1], P, col)
            else:
                q = [(u + sg * 0.03, c - w / 2, z - h / 2), (u + sg * 0.03, c + w / 2, z - h / 2), (u + sg * 0.03, c + w / 2, z + h / 2), (u + sg * 0.03, c - w / 2, z + h / 2)]
                self.face(q if sg < 0 else q[::-1], P, col)
            if text:
                self.text(text, u + sg * 0.04, z, th, c, tcol, w * 0.82, side="L" if sg < 0 else "R")
        if not oval:
            self.box(P, edge, u - 0.03, u + 0.03, c - w / 2, c + w / 2, z - h / 2, z + h / 2, "FKTD")

    # ------------------------------------------------------------------------------------------- output
    def tris(self):
        return sum(len(p[0]) - 2 for p in self.f)

    def _object(self, name, origin):
        """One mesh, one material slot per surface, colours in the active colour attribute."""
        me = bpy.data.meshes.new(name)
        vs, fs = [], []
        for pts, *_ in self.f:
            b = len(vs)
            vs += [(p[0] - origin[0], p[1] + origin[1], p[2]) for p in pts]
            fs.append(tuple(range(b, b + len(pts))))
        me.from_pydata(vs, [], fs)
        slots = sorted({f[1] for f in self.f})
        for s in slots:
            me.materials.append(bpy.data.materials.get(s) or bpy.data.materials.new(s))
        ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        uv = me.uv_layers.new(name="UV")
        li = 0
        for poly, (pts, s, c, uvs) in zip(me.polygons, self.f):
            poly.material_index = slots.index(s)
            for k in range(len(pts)):
                ca.data[li].color = (c[0], c[1], c[2], 1.0)
                uv.data[li].uv = uvs[k] if uvs else (0.0, 0.0)
                li += 1
        me.color_attributes.active_color = ca
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        return "%s: %d verts, %d tris, %d surfaces (%s)" % (name, len(vs), self.tris(), len(slots), " ".join(slots))


def export(file, meshes, origin):
    """Write [(object name, Mesh)] to assets/models/<file>.glb; returns a log line for each."""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    lines = [m._object(name, origin) for name, m in meshes]
    os.makedirs(MODELS, exist_ok=True)
    kw = {}
    if "export_vertex_color" in bpy.ops.export_scene.gltf.get_rna_type().properties.keys():
        kw = dict(export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, file + ".glb"), export_format="GLB",
                              export_materials="EXPORT", export_image_format="NONE", **kw)
    return lines

def _dark(c, k=0.82):
    return "#%02x%02x%02x" % tuple(int(x * k * 255) for x in _hex(c))
