# Medway Drive police helicopter: an invented light twin (docs/POLICE_MODELS.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/pol_heli.py [-- quick]
# Log: tools/blender/pol_heli.log, ends "DONE". "quick": previews only.
#
# Writes assets/models/pol_heli.glb and pol_heli_lod1.glb: nodes Body, MainRotor, TailRotor, SearchPivot (with the
# empty SearchLens), and tools/blender/previews/pol_heli.png. Game space: origin on the ground under the main mast,
# +Y up, nose towards +Z. No textures.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pol_common as C
import pol_kit as K
from pol_kit import loft, word, rrect
from pol_common import Part, log, _nrm
import char_render as RND
import pol_build as B

C.MAT.update({"heli_blue": ((0.010, 0.045, 0.24), 1, 0.15, 0.32, None),
              "heli_yellow": ((0.86, 0.60, 0.015), 1, 0.05, 0.36, None),
              "light_search": ((0.95, 0.96, 1.0), 1, 0.1, 0.1, (1.0, 0.98, 0.92)),
              "light_red": ((0.55, 0.02, 0.02), 1, 0.0, 0.2, (1.0, 0.04, 0.03)),
              "light_green": ((0.02, 0.45, 0.1), 1, 0.0, 0.2, (0.05, 1.0, 0.25)),
              "blade": ((0.045, 0.047, 0.052), 1, 0.1, 0.6, None)})

MAST = np.array([0.0, 3.30, 0.0])
TAILHUB = np.array([0.27, 2.62, -5.72])
SEARCH = np.array([0.0, 0.66, 1.85])
R_MAIN, R_TAIL = 5.05, 0.92

# fuselage stations: z, middle height, half width, half height up, half height down, squareness
STN = [(2.90, 1.19, 0.15, 0.10, 0.09, 2.0), (2.87, 1.19, 0.28, 0.18, 0.16, 2.0), (2.78, 1.20, 0.43, 0.28, 0.25, 2.1), (2.63, 1.22, 0.55, 0.39, 0.33, 2.2), (2.45, 1.25, 0.62, 0.50, 0.39, 2.3),
       (2.05, 1.32, 0.76, 0.76, 0.50, 2.5), (1.60, 1.39, 0.83, 0.94, 0.58, 2.7), (1.10, 1.44, 0.86, 1.03, 0.64, 2.9),
       (0.40, 1.45, 0.87, 1.05, 0.66, 3.0), (-0.40, 1.46, 0.86, 1.04, 0.66, 3.0), (-1.00, 1.52, 0.80, 0.98, 0.64, 2.8),
       (-1.50, 1.68, 0.66, 0.82, 0.56, 2.5), (-2.00, 1.88, 0.46, 0.60, 0.40, 2.2), (-2.50, 2.02, 0.31, 0.42, 0.27, 2.0),
       (-3.20, 2.10, 0.235, 0.29, 0.21, 2.0), (-4.40, 2.18, 0.185, 0.21, 0.175, 2.0), (-5.60, 2.26, 0.14, 0.16, 0.14, 2.0), (-6.05, 2.29, 0.07, 0.10, 0.09, 2.0)]


def stn(z):
    t = np.array(STN)[::-1]
    # monotone-ish smooth interpolation (Catmull-Rom slopes, clamped) so the sides do not facet
    i = int(np.clip(np.searchsorted(t[:, 0], z) - 1, 0, len(t) - 2))
    a, b = t[i], t[i + 1]
    h = b[0] - a[0]
    u = (z - a[0]) / h

    def slope(k):
        if k in (0, len(t) - 1):
            return np.zeros(6)
        d0 = (t[k] - t[k - 1]) / (t[k][0] - t[k - 1][0])
        d1 = (t[k + 1] - t[k]) / (t[k + 1][0] - t[k][0])
        return np.where(d0 * d1 > 0, 2 * d0 * d1 / np.where(d0 + d1 == 0, 1, d0 + d1), 0)
    m0, m1 = slope(i), slope(i + 1)
    return (2 * u ** 3 - 3 * u ** 2 + 1) * a + (u ** 3 - 2 * u ** 2 + u) * h * m0 + (-2 * u ** 3 + 3 * u ** 2) * b + (u ** 3 - u ** 2) * h * m1


def ring(z, n):
    _, ym, w, hu, hd, p = stn(z)
    out = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.5) / n
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** (2 / p), c) * w
        y = math.copysign(abs(s) ** (2 / p), s)
        out.append((x, ym + y * (hu if y > 0 else hd), z))
    return out


def side_x(z, y):
    """Half width of the fuselage at (z, y)."""
    _, ym, w, hu, hd, p = stn(z)
    t = min(abs(y - ym) / (hu if y > ym else hd), 0.999)
    return w * (1 - t ** p) ** (1 / p)


def poly_fn(poly, r=0.0, view="side"):
    """> 0 inside a convex outline (z, y), grown by r."""
    P = [np.array(p, float) for p in poly]
    c = np.mean(P, 0)
    E = []
    for a, b in zip(P, P[1:] + P[:1]):
        n = _nrm(np.array([-(b - a)[1], (b - a)[0]]))
        E.append((a, n if np.dot(n, c - a) > 0 else -n))
    return lambda p: min(float(np.dot(np.array([p[2], p[1]]) - a, n)) for a, n in E) + r


def windows():
    """(name, implicit function): the wrap-round windscreen in two halves, chin windows, front doors, cabin."""
    out = []
    # windscreen: ahead of a raked pillar line, above a dipping sill, below the brow, off a centre post
    ws = lambda p: min(p[2] - (1.62 + 0.42 * (1.95 - p[1])), p[1] - (1.36 - 0.10 * abs(p[0])), 2.18 - p[1], abs(p[0]) - 0.03, 0.80 * 1.0)
    out.append(ws)
    out.append(lambda p: min(p[2] - 2.02, 2.62 - p[2], 1.13 - p[1] - 0.05 * (p[2] - 2.3), p[1] - 0.90, abs(p[0]) - 0.17))   # chin
    out.append(poly_fn([(1.50, 2.12), (0.86, 2.14), (0.86, 1.42), (1.84, 1.38)]))
    out.append(poly_fn([(0.70, 2.14), (-0.12, 2.14), (-0.12, 1.45), (0.70, 1.44)]))
    out.append(poly_fn([(-0.28, 2.13), (-0.92, 2.08), (-1.02, 1.62), (-0.28, 1.47)]))
    return out


def build(lod):
    L0 = lod == 0
    P = {k: Part() for k in ("Body", "MainRotor", "TailRotor", "SearchPivot")}
    b = P["Body"]
    n = 28 if L0 else 14
    if L0:
        zs = sorted({s[0] for s in STN} | set(np.round(np.arange(-1.4, 2.7, 0.21), 3)) | {-2.8, -3.8, -5.0}, reverse=True)
        zs = [z for i, z in enumerate(zs) if i == 0 or zs[i - 1] - z > 0.05]
    else:
        zs = [2.90, 2.72, 2.30, 1.75, 1.1, -0.2, -1.0, -1.5, -2.0, -2.6, -4.4, -6.05]
    loft(b, [ring(z, n) for z in zs], "heli_blue", crease=0.5, inside=None)
    # livery: yellow over the back and in one leaning slash behind the doors; blue nose, belly and boom tip
    yel = lambda p: max(min(p[1] - (2.13 + 0.05 * p[2]) if p[2] > -1.6 else p[1] - 2.05 - 0.055 * (-1.6 - p[2]), 1.25 - p[2]),
                        min(p[2] + 1.75 - 0.55 * (p[1] - 1.5), -0.98 - p[2] + 0.55 * (p[1] - 1.5)),
                        min(-3.55 - p[2], p[2] + 4.55))
    b.split(yel, "heli_yellow", ("heli_blue",))
    # windows: a black surround first, the tinted glass inside it
    paints = ("heli_blue", "heli_yellow")
    for f in windows():
        if L0:
            b.split(lambda p, f=f: f(p) + 0.035, "trim_black", paints)
        b.split(f, "glass_tint", ("trim_black",) if L0 else paints)
    if L0:      # door shut lines, as thin dark strips on the skin
        for z, y0, y1 in ((0.78, 0.98, 1.39), (-0.20, 0.98, 1.40), (1.92, 1.08, 1.34)):
            for sx in (1, -1):
                ys = np.linspace(y0, y1, 4)
                for a, c in zip(ys[:-1], ys[1:]):
                    b.flat([(sx * (side_x(z + d, y) + 0.004), y, z + d) for d, y in ((-0.006, a), (0.006, a), (0.006, c), (-0.006, c))], "trim_black", (sx, 0, 0))
        for sx in (1, -1):
            for z in (0.92, -0.05):
                b.box((sx * (side_x(z, 1.30) + 0.012), 1.30, z), (0.025, 0.03, 0.15), "trim_black")
    # POLICE along both sides under the cabin windows and under the belly
    def side_word(h, z0, y0, sx, mat):
        qs, w = word("POLICE", h)
        for q in qs:
            nb = 5 if L0 else 1         # in bands, so the letters follow the curve of the side
            for i in range(nb):
                y1, y2 = h * i / nb, h * (i + 1) / nb
                pts = []
                for a, c in K.clip2(q, [(-1, y1), (9, y1), (9, y2), (-1, y2)]) if L0 else q:
                    z, y = z0 - sx * (a - w / 2), y0 + c - h / 2
                    pts.append((sx * (side_x(z, y) + (0.009 if L0 else 0.02)), y, z))
                if len(pts) >= 3:
                    b.flat(pts, mat, (sx, 0, 0))
    for sx in (1, -1):
        side_word(0.30, 0.30, 1.175, sx, "police_white")
    if L0:
        qs, w = word("POLICE", 0.42)
        for q in qs:        # read from below with the nose up the page
            b.flat([(a - w / 2, 1.45 - 0.66 - 0.012, 0.1 + c) for a, c in q], "police_white", (0, -1, 0))

    # engine deck: two nacelles either side of the gearbox fairing, intakes ahead, exhausts behind
    def nac(x, sc):
        rg = []
        for z, k in ((0.62, 0.72), (0.50, 0.9), (0.0, 1.0), (-0.70, 1.0), (-1.20, 0.8), (-1.36, 0.62)):
            rg.append([(x + a * k, 2.56 + c * k - (0.06 if z < -1 else 0), z) for a, c in rrect(0.46 * sc, 0.46, 0.14, 2 if L0 else 1)])
        return rg
    for sx in (1, -1):
        rg = nac(sx * 0.36, 1.0)
        loft(b, rg if L0 else [rg[0], rg[2], rg[3], rg[5]], "heli_yellow", crease=0.3, cap=(False, False))
        c0 = np.mean(np.array(rg[0]), 0)
        loft(b, [rg[0], [tuple(c0 + (np.array(p) - c0) * 0.82 + np.array([0, 0, -0.02])) for p in rg[0]]], "steel", cap=(False, True)) if L0 else None
        inner = [tuple(c0 + (np.array(p) - c0) * (0.80 if L0 else 1.0) + np.array([0, 0, -0.012 if L0 else 0])) for p in rg[0]]
        for k in range(1, len(inner) - 1):
            b.flat([inner[0], inner[k], inner[k + 1]], "trim_black", (0, 0, 1))
        if L0:
            for y in (2.46, 2.56, 2.66):
                b.box((sx * 0.36, y, 0.625), (0.26, 0.014, 0.02), "steel")
        # exhaust stub, turned out
        a, c = np.array([sx * 0.36, 2.50, -1.30]), np.array([sx * 0.50, 2.54, -1.66])
        b.cyl(a, c, 0.135, 12 if L0 else 6, "steel", r2=0.125, cap_b="trim_black")
    fair = [(0.75, 0.10, 2.42, 0.10), (0.45, 0.19, 2.60, 0.24), (0.15, 0.22, 2.72, 0.32), (-0.35, 0.22, 2.74, 0.34), (-1.0, 0.17, 2.62, 0.24), (-1.7, 0.08, 2.44, 0.10)]
    loft(b, [[(a, y + c, z) for a, c in rrect(w * 2, h, min(w, h / 2) * 0.8, 2 if L0 else 1)] for z, w, y, h in fair], "heli_yellow", crease=0.2)
    b.cyl((0, 2.84, 0), (0, 3.22, 0), 0.10, 10 if L0 else 5, "steel", r2=0.055)
    # tail: a swept fin leaning over the hub, a tailplane with end plates, a ventral skid
    def fin(prof, x, th, mat):
        pr = [np.array([x, y, z]) for z, y in prof]
        c = np.mean(pr, 0)
        rg = [[p * 1.0 + (c - p) * k + np.array([d, 0, 0]) for p in pr] for d, k in ((-th / 2, 0.10), (-th * 0.3, 0.0), (th * 0.3, 0.0), (th / 2, 0.10))]
        loft(b, rg if L0 else [rg[1], rg[2]], mat, crease=0.5)
    fin([(-5.35, 2.30), (-6.02, 3.62), (-6.38, 3.62), (-6.22, 2.95), (-6.02, 2.20)], 0.0, 0.10, "heli_yellow")
    fin([(-5.45, 2.20), (-6.02, 2.24), (-6.20, 1.72), (-5.98, 1.70)], 0.0, 0.08, "heli_blue")
    for sx in (1, -1):
        rg = [[(x, 2.24 + dy, z) for dy, z in ((0.0, z0), (0.035, z0 - 0.12), (0.0, z1), (-0.03, z0 - 0.12))] for x, z0, z1 in ((sx * 0.12, -4.72, -5.18), (sx * 1.18, -4.84, -5.16))]
        loft(b, rg, "heli_blue", crease=0.4)
        fin([(-4.72, 2.42), (-5.10, 2.74), (-5.32, 2.74), (-5.26, 2.02), (-4.98, 2.00)], sx * 1.18, 0.05, "heli_yellow")
        b.blob((sx * 1.22, 2.36, -4.98), (0.035, 0.035, 0.06), "light_green" if sx < 0 else "light_red", 6 if L0 else 4, 4 if L0 else 2)
    # tail rotor gearbox on the +x side
    b.cyl((0.05, TAILHUB[1], TAILHUB[2]), (TAILHUB[0] - 0.05, TAILHUB[1], TAILHUB[2]), 0.10, 10 if L0 else 5, "trim_black", r2=0.07, cap_b="trim_black")
    # skids: two tubes with turned-up toes on two bowed cross tubes, a step each side
    sg = 10 if L0 else 4
    for sx in (1, -1):
        x = sx * 1.02
        pts = [(x, 0.30, 2.18), (x, 0.13, 2.02), (x, 0.055, 1.78), (x, 0.055, -1.35)]
        for a, c in zip(pts[:-1], pts[1:]):
            b.cyl(a, c, 0.055, sg, "trim_black", cap_a="trim_black", cap_b="trim_black")
        for z in (1.30, -0.75):
            q = [(sx * 0.42, 0.86, z), (sx * 0.72, 0.66, z), (sx * 0.95, 0.28, z), (x, 0.06, z)]
            for a, c in zip(q[:-1], q[1:]):
                b.cyl(a, c, 0.045, sg, "trim_black")
        if L0:
            b.box((sx * 0.98, 0.42, 0.35), (0.20, 0.03, 1.5), "trim_black")
            for z in (0.95, -0.25):
                b.beam((sx * 0.98, 0.42, z), (x, 0.09, z), 0.03, 0.03, "trim_black", (0, 0, 1))
    # beacons, belly aerials, a camera ball on the left cheek, loudspeaker box
    b.blob((0, 2.93, -0.62), (0.07, 0.07, 0.07), "light_blue", 8 if L0 else 5, 4 if L0 else 2)
    b.blob((0, 0.755, -0.55), (0.08, 0.06, 0.08), "light_blue", 8 if L0 else 5, 4 if L0 else 2)
    b.blob((0, 3.64, -6.22), (0.05, 0.05, 0.08), "light_red", 6 if L0 else 4, 4 if L0 else 2)
    if L0:
        for z in (-0.95, 0.75):
            b.beam((0, 0.86, z), (0, 0.55, z - 0.07), 0.012, 0.10, "trim_black", (0, 0, 1))
        for sx in (1, -1):
            b.box((sx * 0.80, 0.80, -0.35), (0.16, 0.20, 0.42), "trim_black")
        b.beam((-0.68, 1.02, 1.95), (-0.92, 0.88, 1.98), 0.06, 0.06, "trim_black")
        b.blob((-0.98, 0.80, 2.0), (0.15, 0.16, 0.15), "trim_black", 12, 8)
        b.cyl((-0.98, 0.80, 2.11), (-0.98, 0.80, 2.16), 0.07, 10, "trim_black", cap_b="glass_tint")
        for sx in (1, -1):      # wipers
            p0, p1 = (sx * 0.12, 1.42), (sx * 0.36, 1.86)
            hit = []
            for x, y in (p0, p1):
                zz = np.linspace(2.85, 1.5, 400)
                z = next((v for v in zz if abs(stn(v)[1] - y) < stn(v)[3 if y > stn(v)[1] else 4] and side_x(v, y) >= abs(x)), 1.8)
                hit.append(np.array([x, y, z + 0.025]))
            b.beam(hit[0], hit[1], 0.022, 0.016, "rubber", (0, 0, 1))
        b.cyl((0.18, 0.98, 2.72), (0.18, 0.98, 3.02), 0.012, 5, "steel")
    b.box((0, 0.80, SEARCH[2] - 0.0), (0.30, 0.07, 0.30), "trim_black")

    # ---- main rotor: hub, grips and four blades with a droop, a little twist and pale tips
    r = P["MainRotor"]
    r.cyl(MAST - [0, 0.10, 0], MAST + [0, 0.05, 0], 0.17, 12 if L0 else 6, "steel", cap_a="steel", cap_b="steel")
    r.cyl(MAST + [0, 0.05, 0], MAST + [0, 0.13, 0], 0.10, 10 if L0 else 5, "trim_black", r2=0.05, cap_b="trim_black")
    for k in range(4):
        a = math.pi / 2 * k + math.pi / 4
        d, t = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        r.beam(MAST + d * 0.12, MAST + d * 0.75, 0.13, 0.07, "steel")
        if L0:
            r.beam(MAST + d * 0.25 + t * 0.11 - [0, 0.08, 0], MAST + d * 0.62 + t * 0.11, 0.03, 0.03, "trim_black")
        R = [0.62, 0.95, 1.6, 2.6, 3.6, 4.55] if L0 else [0.62, 2.6, 4.55]

        def sec(q):
            ch = 0.30 if q > 0.9 else 0.16
            droop = -0.012 * q * q * 0.6
            tw = math.radians(7 - 1.3 * q)
            u = t * math.cos(tw) + np.array([0, 1, 0]) * math.sin(tw)
            v = np.array([0, 1, 0]) * math.cos(tw) - t * math.sin(tw)
            c = MAST + d * q + np.array([0, droop, 0])
            pr = ((0.30, 0.0), (0.12, 0.022), (-0.70, 0.0), (0.12, -0.014)) if not L0 else ((0.30, 0.0), (0.22, 0.017), (0.0, 0.022), (-0.70, 0.002), (0.0, -0.014), (0.22, -0.010))
            return [c + u * a_ * ch + v * b_ for a_, b_ in pr]
        loft(r, [sec(q) for q in R], "blade", crease=0.3, cap=(True, False))
        loft(r, [sec(4.55), sec(R_MAIN)], "heli_yellow", crease=0.3, cap=(False, True))
    # ---- tail rotor: axle along x
    q = P["TailRotor"]
    X = np.array([1.0, 0, 0])
    q.cyl(TAILHUB - X * 0.05, TAILHUB + X * 0.07, 0.085, 10 if L0 else 5, "steel", cap_a="steel", cap_b="steel")
    for k in range(4):
        a = math.pi / 2 * k + 0.3
        d = np.array([0, math.cos(a), math.sin(a)])
        t = np.cross(X, d)
        u = t * math.cos(0.2) + X * math.sin(0.2)
        v = np.cross(d, u)
        f = lambda s, ch: [TAILHUB + X * 0.02 + d * s + u * e * ch + v * g for e, g in ((0.35, 0), (0.05, 0.011), (-0.65, 0), (0.05, -0.011))]
        loft(q, [f(0.06, 0.09), f(0.22, 0.15), f(0.72, 0.15)] if L0 else [f(0.06, 0.12), f(0.72, 0.15)], "blade", crease=0.3, cap=(True, False))
        loft(q, [f(0.72, 0.15), f(R_TAIL, 0.14)], "heli_yellow", crease=0.3, cap=(False, True))
    # ---- searchlight: a drum in a yoke, shining along +Z at rest
    s = P["SearchPivot"]
    m = 16 if L0 else 7
    s.cyl(SEARCH + [0, 0.10, 0], SEARCH + [0, 0.17, 0], 0.09, m, "steel", cap_a="steel")
    if L0:
        for sx in (1, -1):
            s.beam(SEARCH + [sx * 0.19, 0.12, 0], SEARCH + [sx * 0.19, -0.02, 0], 0.03, 0.07, "steel", (0, 0, 1))
        s.beam(SEARCH + [-0.20, 0.12, 0], SEARCH + [0.20, 0.12, 0], 0.07, 0.03, "steel", (0, 0, 1))
    s.cyl(SEARCH - [0, 0, 0.17], SEARCH + [0, 0, 0.17], 0.13, m, "trim_black", r2=0.165, cap_a="trim_black")
    s.cyl(SEARCH + [0, 0, 0.17], SEARCH + [0, 0, 0.16], 0.165, m, "steel", r2=0.14)
    s.cyl(SEARCH + [0, 0, 0.12], SEARCH + [0, 0, 0.155], 0.145, m, "light_search", cap_b="light_search")
    return P


ORIGIN = {"Body": (0, 0, 0), "MainRotor": MAST, "TailRotor": TAILHUB, "SearchPivot": SEARCH}


def main(quick):
    C.reset()
    sets = {}
    for lod in (0, 1):
        P = build(lod)
        pre = "L1_" if lod else ""
        obs = [C.make_object(pre + k, p, ORIGIN[k]) for k, p in P.items()]
        obs.append(C.make_empty(pre + "SearchLens", SEARCH + np.array([0, 0, 0.18]), obs[3]))
        sets[lod] = obs
        cnt = {k: p.tris() for k, p in P.items()}
        V = np.concatenate([np.array(p.v) for p in P.values()])
        F = np.array(P["Body"].v)
        log("LOD%d %d tris %s; materials %s" % (lod, sum(cnt.values()), cnt, sorted({m for p in P.values() for m in p.m})))
        log("  bounds %s .. %s; body %s .. %s" % (np.round(V.min(0), 2), np.round(V.max(0), 2), np.round(F.min(0), 2), np.round(F.max(0), 2)))
        if not quick:
            C.export(os.path.join(C.MODELS, "pol_heli%s.glb" % ("_lod1" if lod else "")), obs, pre)
    RND.setup_scene(res=(960, 600))
    for o in bpy.context.scene.objects:
        if o.name == "_pv_ground":
            o.location.z = -0.002
    shots = [("f34", 0, (1.0, -1.3, 0.35), 17, 50, (0, 1.2, 1.7)), ("r34", 0, (-1.0, 1.2, 0.45), 17, 50, (0, 1.2, 1.7)),
             ("side", 0, (1, 0, 0.05), 24, 70, (0, 1.6, 1.9)), ("below", 0, (0.5, -0.9, -0.75), 16, 50, (0, 1.0, 1.7)),
             ("front", 0, (0, -1, 0.08), 14, 70, (0, 0, 1.8)), ("nose", 0, (0.8, -1, 0.15), 6.5, 50, (0, -1.0, 1.5)),
             ("tail", 0, (1.0, 0.8, 0.25), 6.5, 50, (0, 5.4, 2.6)), ("lod1", 1, (1.0, -1.3, 0.35), 17, 50, (0, 1.2, 1.7))]
    paths = []
    for name, k, d, dist, lens, tgt in shots:
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        g = bpy.data.objects.get("_pv_ground")
        if g:
            g.hide_render = name == "below"
        p = os.path.join(C.TMP, "pol_heli_%s.png" % name)
        RND.shoot(p, tgt, d, dist, lens=lens)
        paths.append(p)
    B.tile(paths, os.path.join(C.PREVIEWS, "pol_heli.png"), 4)
    log("preview pol_heli.png")


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "pol_heli.log"))
    try:
        main("quick" in sys.argv)
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
