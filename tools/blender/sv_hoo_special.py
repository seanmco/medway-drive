# Two one-off houses of Hoo St Werburgh in more detail than the shared types: house_a (a row of four) and house_b (a pair).
# Run: blender-launcher.exe --background --python <abs>/sv_hoo_special.py -> assets/models/sv_hoo_special.glb + sv_hoo_special.log
# Same axes, materials and part numbers as sv_hoo_houses.py, whose small tools are used here (only its first part is read,
# not the models it writes). Placed by SPECIAL in scripts/lm_sv_hoo_knights.gd. Meshes: sa, sa_far, sb, sb_far.
import os
_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, "sv_hoo_houses.py"), encoding="utf-8").read()
exec(compile(_src.split("\ntry:\n    for o in list(")[0], "sv_hoo_houses.py", "exec"))
OUT = os.path.join(ROOT, "assets", "models", "sv_hoo_special.glb")
LOG = os.path.join(HERE, "sv_hoo_special.log")
NRM = {"f": (0, -1, 0), "b": (0, 1, 0), "l": (-1, 0, 0), "r": (1, 0, 0)}


def quad(m, mat, F, N, a, b, za, zb, d, part=0):
    (xa, ya), (xb, yb) = F(a, d), F(b, d)
    m.poly(mat, [(xa, ya, za), (xb, yb, za), (xb, yb, zb), (xa, ya, zb)], N, part)


def pane(m, mat, side, at, u0, u1, z0, z1, holes, deep=0.1, part=0):
    """An upright wall face with openings [(u0, u1, z0, z1)] and their reveals, `deep` into the wall."""
    F, N = face(side, at), NRM[side]
    if FAR:
        quad(m, mat, F, N, u0, u1, z0, z1, 0, part)
        return
    cuts = sorted({u0, u1} | {c for h in holes for c in h[:2] if u0 < c < u1})
    for a, b in zip(cuts, cuts[1:]):
        z = z0
        for h in sorted((h for h in holes if h[0] <= a + 1e-6 and h[1] >= b - 1e-6), key=lambda h: h[2]):
            if h[2] > z + 1e-6:
                quad(m, mat, F, N, a, b, z, h[2], 0, part)
            z = h[3]
        if z < z1 - 1e-6:
            quad(m, mat, F, N, a, b, z, z1, 0, part)
    along = F(1, 0)[0] - F(0, 0)[0], F(1, 0)[1] - F(0, 0)[1]
    for a, b, za, zb in holes:
        for u, s in ((a, 1), (b, -1)):
            (xa, ya), (xb, yb) = F(u, 0), F(u, -deep)
            m.poly(mat, [(xa, ya, za), (xb, yb, za), (xb, yb, zb), (xa, ya, zb)], (along[0] * s, along[1] * s, 0), part)
        for z, s in ((za, 1), (zb, -1)):
            (xa, ya), (xb, yb), (xc, yc), (xd, yd) = F(a, 0), F(b, 0), F(b, -deep), F(a, -deep)
            m.poly(mat, [(xa, ya, z), (xb, yb, z), (xc, yc, z), (xd, yd, z)], (0, 0, s), part)


def casement(m, side, at, cu, z0, w, h, opens=(1,), lights=3, back=0.1, sill=CONC, top=0.36):
    """White window set `back` into the wall: a small opening top light in the lights named by `opens`."""
    F, N = face(side, at), NRM[side]
    m.wid += 1
    u0, u1 = cu - w / 2, cu + w / 2
    if FAR:
        quad(m, PAINT, F, N, u0, u1, z0, z0 + h, 0.03, FRAME)
        quad(m, GLASS, F, N, u0 + 0.12, u1 - 0.12, z0 + 0.12, z0 + h - 0.12, 0.05, m.wid)
        return
    d, t = -back, 0.07
    ends = "nlr" if side in "fb" else "nfb"
    quad(m, GLASS, F, N, u0, u1, z0, z0 + h, d + 0.02, m.wid)
    for a, b in ((u0, u0 + t), (u1 - t, u1)):
        obox(m, PAINT, F, a, b, d, d + 0.07, z0, z0 + h, FRAME, "ntu")
    for a, b in ((z0, z0 + t), (z0 + h - t, z0 + h)):
        obox(m, PAINT, F, u0, u1, d, d + 0.071, a, b, FRAME, ends)
    for i in range(1, lights):
        c = u0 + w * i / lights
        obox(m, PAINT, F, c - 0.04, c + 0.04, d, d + 0.066, z0 + t, z0 + h - t, FRAME, "ntu")
    for i in opens:
        a, b = u0 + w * i / lights + 0.01, u0 + w * (i + 1) / lights - 0.01
        zt, zb = z0 + h - 0.035, z0 + h - top
        # the sash stands proud of the frame, with its own four rails
        for p, q in ((a, a + 0.085), (b - 0.085, b)):
            obox(m, PAINT, F, p, q, d + 0.02, d + 0.1, zb, zt, FRAME, "nu")
        for p, q in ((zb, zb + 0.08), (zt - 0.08, zt)):
            obox(m, PAINT, F, a, b, d + 0.02, d + 0.101, p, q, FRAME)
    if sill is not None:
        obox(m, PAINT, F, u0 - 0.07, u1 + 0.07, -back, 0.07, z0 - 0.07, z0, sill)


def leaf(m, side, at, cu, style, z=0.12, w=0.9, h=2.05, back=0.1, part=DOOR, fr=FRAME):
    """Front door with raised panels, handle, letter box and glass: "arch", "two", "wood", "tall" or "half". fr: its frame."""
    F, N = face(side, at), NRM[side]
    m.wid += 1
    if FAR:
        quad(m, PAINT, F, N, cu - w / 2, cu + w / 2, 0, z + h, 0.03, part)
        return
    d = -back
    u0, u1 = cu - w / 2, cu + w / 2
    quad(m, PAINT, F, N, u0, u1, z, z + h, d + 0.03, part)
    for a, b in ((u0 - 0.07, u0 + 0.01), (u1 - 0.01, u1 + 0.07)):
        obox(m, PAINT, F, a, b, d, d + 0.08, z, z + h + 0.07, fr, "nu")
    obox(m, PAINT, F, u0, u1, d, d + 0.08, z + h - 0.005, z + h + 0.07, fr)
    obox(m, PAINT, F, u0 - 0.07, u1 + 0.07, d, 0.06, z - 0.06, z, CONC)
    def flat(mat, pts, dd, p):
        m.poly(mat, [(*F(u, dd), v) for u, v in pts], N, p)
    def field(a, b, za, zb):
        # a raised panel: a slim rim round a sunk face
        for p, q, r, s in ((a, b, za, za + 0.035), (a, b, zb - 0.035, zb), (a, a + 0.035, za, zb), (b - 0.035, b, za, zb)):
            obox(m, PAINT, F, p, q, d + 0.02, d + 0.05, r, s, part)
    def arched(a, b, za, zb, rise, dd, mat, p):
        # a pane with a round top
        c, r = (a + b) / 2, (b - a) / 2
        flat(mat, [(a, za), (b, za)] + [(c + r * math.cos(math.pi * i / 8), zb - rise + rise * math.sin(math.pi * i / 8)) for i in range(9)], d + dd, p)
    if style == "two":
        # wood, two tall narrow panes side by side, a panel under each
        for a, b in ((cu - 0.31, cu - 0.05), (cu + 0.05, cu + 0.31)):
            arched(a, b, z + 0.93, z + 1.9, 0.12, 0.045, GLASS, m.wid)
            field(a, b, z + 0.16, z + 0.66)
    elif style == "wood":
        for a, b in ((cu - 0.33, cu - 0.04), (cu + 0.04, cu + 0.33)):
            for za, zb in ((0.16, 0.66), (0.9, 1.4), (1.46, 1.9)):
                field(a, b, z + za, z + zb)
        flat(GLASS, [(cu - 0.09, z + 1.5), (cu + 0.09, z + 1.5), (cu + 0.09, z + 1.86), (cu - 0.09, z + 1.86)], 0.056 + d, m.wid)
    elif style == "arch":
        # one pane with an arched top in the upper half, two tall panels below
        arched(cu - 0.24, cu + 0.24, z + 1.05, z + 1.83, 0.13, 0.044, PAINT, WHITE)
        arched(cu - 0.18, cu + 0.18, z + 1.11, z + 1.77, 0.1, 0.052, GLASS, m.wid)
        for a, b in ((cu - 0.27, cu - 0.04), (cu + 0.04, cu + 0.27)):
            field(a, b, z + 0.16, z + 0.66)
    else:
        z0 = z + (0.3 if style == "tall" else 1.0)
        obox(m, PAINT, F, cu - 0.27, cu + 0.27, d + 0.02, d + 0.05, z0, z + h - 0.16, FRAME)
        quad(m, GLASS, F, N, cu - 0.22, cu + 0.22, z0 + 0.05, z + h - 0.21, d + 0.057, m.wid)
        if style == "half":
            field(u0 + 0.12, u1 - 0.12, z + 0.16, z + 0.82)
    obox(m, PAINT, F, cu - 0.13, cu + 0.13, d + 0.02, d + 0.045, z + 0.72, z + 0.78, PANEL)      # letter box
    obox(m, PAINT, F, u1 - 0.1, u1 - 0.05, d + 0.02, d + 0.05, z + 0.93, z + 1.15, PANEL)        # handle
    obox(m, PAINT, F, u1 - 0.2, u1 - 0.06, d + 0.05, d + 0.075, z + 1.06, z + 1.085, PANEL)


def rail(m, x0, x1, y, z, part, side="f"):
    """Half-round gutter along x."""
    if FAR:
        return
    s = -1 if side == "f" else 1
    pts = [(0.0, 0.0), (0.012, -0.055), (0.055, -0.08), (0.1, -0.055), (0.112, 0.0)]
    for (a, za), (b, zb) in zip(pts, pts[1:]):
        m.poly(PAINT, [(x0, y + s * a, z + za), (x1, y + s * a, z + za), (x1, y + s * b, z + zb), (x0, y + s * b, z + zb)], (0, s * (zb - za + 0.02), -1 if za > -0.07 or zb > -0.07 else -1), part)
    m.poly(PAINT, [(x0, y, z - 0.015), (x1, y, z - 0.015), (x1, y + s * 0.112, z - 0.015), (x0, y + s * 0.112, z - 0.015)], (0, 0, 1), DARK)


def round_pipe(m, x, y, z0, z1, part, r=0.036):
    if FAR:
        return
    k = 6
    ring = [(x + r * math.cos(math.tau * j / k), y - 0.055 + r * math.sin(math.tau * j / k)) for j in range(k)]
    for j in range(k):
        a, b = ring[j], ring[(j + 1) % k]
        m.poly(PAINT, [(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], ((a[0] + b[0]) / 2 - x, (a[1] + b[1]) / 2 - y + 0.055, 0), part)
    z = z0 + 0.25
    while z < z1:
        m.box(PAINT, x - 0.055, x + 0.055, y - 0.1, y, z, z + 0.035, part, "b")
        z += 0.95


def stack(m, x, y, z0, z1, w=0.86, d=0.6, pots=2, old=0):
    """Squat brick chimney: two oversailing courses, mortar on top, round pots. old=1: brown weathered brick (the shader's part 1)."""
    m.box(BRICK, x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0, z1, old, "u")
    if FAR:
        return
    for a, b, g in ((z1 - 0.24, z1 - 0.16, 0.035), (z1 - 0.16, z1 - 0.06, 0.065)):
        m.box(BRICK, x - w / 2 - g, x + w / 2 + g, y - d / 2 - g, y + d / 2 + g, a, b, old)
    ring_faces(m, PAINT, (x - w / 2, x + w / 2, y - d / 2, y + d / 2, z1), (x - w / 2 + 0.16, x + w / 2 - 0.16, y - d / 2 + 0.14, y + d / 2 - 0.14, z1 + 0.09), CONC, 1.0)
    m.box(PAINT, x - w / 2 + 0.16, x + w / 2 - 0.16, y - d / 2 + 0.14, y + d / 2 - 0.14, z1 + 0.08, z1 + 0.09, CONC, "ulrfb")
    k = 10
    for i in range(pots):
        px = x + (i - (pots - 1) / 2) * 0.38
        lv = [(0.115, z1 + 0.02), (0.095, z1 + 0.22), (0.125, z1 + 0.23), (0.125, z1 + 0.28)]
        P = lambda r, j: (px + r * math.cos(math.tau * j / k), y + r * math.sin(math.tau * j / k))
        for (r0, a), (r1, b) in zip(lv, lv[1:]):
            for j in range(k):
                p, q, r, s = P(r0, j), P(r0, j + 1), P(r1, j + 1), P(r1, j)
                m.poly(PAINT, [(*p, a), (*q, a), (*r, b), (*s, b)], ((p[0] + q[0]) / 2 - px, (p[1] + q[1]) / 2 - y, 0.0 if r1 <= r0 else -0.01), POT)
        m.poly(PAINT, [(*P(0.125, j), z1 + 0.27) for j in range(k)], (0, 0, 1), DARK)


def aerial(m, x, y, z0, z1, way=1):
    if FAR:
        return
    m.box(PAINT, x - 0.017, x + 0.017, y - 0.017, y + 0.017, z0, z1, FELT, "u")
    a, b = sorted((x - way * 0.15, x + way * 0.75))
    m.box(PAINT, a, b, y - 0.012, y + 0.012, z1 - 0.06, z1 - 0.036, FELT)
    for i in range(7):
        c = x + way * (0.02 + i * 0.115)
        m.box(PAINT, c - 0.008, c + 0.008, y - 0.21 + 0.012 * i, y + 0.21 - 0.012 * i, z1 - 0.054, z1 - 0.038, FELT, "u")


def tile_ends(m, a, b, z, out, mat=ROOF, step=0.3):
    """The lowest course of tiles as it ends at the eaves: every tile a small thick lip."""
    if FAR:
        return
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(1, round(L / step))
    for i in range(n):
        p, q = (i + 0.08) / n, (i + 0.72) / n
        x0, y0, x1, y1 = a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p, a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q
        o = 0.03
        m.poly(mat, [(x0 + out[0] * o, y0 + out[1] * o, z - 0.045), (x1 + out[0] * o, y1 + out[1] * o, z - 0.045), (x1 + out[0] * o, y1 + out[1] * o, z + 0.015), (x0 + out[0] * o, y0 + out[1] * o, z + 0.015)], (out[0], out[1], 0))
        m.poly(mat, [(x0 + out[0] * o, y0 + out[1] * o, z + 0.015), (x1 + out[0] * o, y1 + out[1] * o, z + 0.015), (x1 - out[0] * 0.14, y1 - out[1] * 0.14, z + 0.075), (x0 - out[0] * 0.14, y0 - out[1] * 0.14, z + 0.075)], (out[0], out[1], 2))


def mansard(m, h, D, lip, eav, zr, hipin, sill, head, bands, back_bands, side_win, joints, inset=0.42, fine=0):
    """The tile-hung upper floor leaning in under a shallow hipped roof. bands: long flat dormers [x0, x1, [[x, width, lights, opens]]]
    whose windows and hung tiles stand upright in one plane; the roof runs out over them. fine=1: small tiles there (the shader's part 1)."""
    brk, fl = lip + 0.3, 0.155
    lean = lambda z: 0.03 - (z - brk) * (inset + 0.03) / (eav - brk)      # how far out of the brick line the tiles stand at z
    R = lambda o, z: (-h - o, h + o, -o, D + o, z)
    if not FAR:
        ring_faces(m, PAINT, R(0.0, lip - 0.02), R(fl - 0.02, lip - 0.02), WHITE, -5)
        ring_faces(m, PAINT, R(fl - 0.02, lip - 0.09), R(fl - 0.015, lip + 0.03), WHITE, 0)
        for a, b, o in (((-h - fl, -fl), (h + fl, -fl), (0, -1)), ((-h - fl, D + fl), (h + fl, D + fl), (0, 1)), ((-h - fl, -fl), (-h - fl, D + fl), (-1, 0)), ((h + fl, -fl), (h + fl, D + fl), (1, 0))):
            tile_ends(m, a, b, lip + 0.06, o, HUNG)
    ring_faces(m, HUNG, R(fl, lip + 0.02), R(0.03, brk))
    # sides: whole slopes
    for s in (-1, 1):
        a, b = 0.03, lean(eav)
        m.poly(HUNG, [(s * (h + a), -a, brk), (s * (h + a), D + a, brk), (s * (h + b), D + b, eav), (s * (h + b), -b, eav)], (s, 0, 0.3))
    k = (zr - eav) / (D / 2 - inset)
    for front in (True, False):
        Y = (lambda o: -o) if front else (lambda o: D + o)
        out = -1 if front else 1
        def slope(x0, x1, za, zb):
            """x0 / x1: None = as far as the corner"""
            X = lambda x, s, z: s * (h + lean(z)) if x is None else x
            m.poly(HUNG, [(X(x0, -1, za), Y(lean(za)), za), (X(x1, 1, za), Y(lean(za)), za), (X(x1, 1, zb), Y(lean(zb)), zb), (X(x0, -1, zb), Y(lean(zb)), zb)], (0, out, 0.3))
        zs = sill - 0.08
        bs = bands if front else back_bands
        slope(None, None, brk, zs)
        edges = [None] + [e for b in bs for e in (b[0], b[1])] + [None]
        for i in range(0, len(edges), 2):
            slope(edges[i], edges[i + 1], zs, eav)
        side = "f" if front else "b"
        ob = lean(zs) + 0.015
        at = Y(ob)
        for x0, x1, wins in bs:
            holes = [(c - w / 2, c + w / 2, sill, head) for c, w, l, o in wins]
            pane(m, HUNG, side, at, x0, x1, zs, eav + 0.02, holes, 0.05, fine)
            for c, w, l, o in wins:
                casement(m, side, at, c, sill, w, head - sill, o, l, 0.05, None, 0.34)
                if not FAR:
                    F = face(side, at)
                    obox(m, PAINT, F, c - w / 2 - 0.05, c + w / 2 + 0.05, -0.05, 0.05, sill - 0.05, sill, WHITE)
                    for q in (c - w / 2 - 0.05, c + w / 2):
                        obox(m, PAINT, F, q, q + 0.05, -0.05, 0.025, sill, head, WHITE, "ntu")
            for x, s in ((x0, -1), (x1, 1)):
                m.poly(HUNG, [(x, at, zs), (x, at, eav), (x, Y(lean(eav)), eav)], (s, 0, 0))
                if not FAR:
                    m.box(PAINT, min(x, x + s * 0.03), max(x, x + s * 0.03), min(at + out * 0.03, at - out * 0.08), max(at + out * 0.03, at - out * 0.08), zs, eav, DARK, "u")
            if not FAR:
                m.box(PAINT, x0, x1, min(at, at + out * 0.05), max(at, at + out * 0.05), zs - 0.03, zs + 0.01, DARK)       # the lead under the band
            # the roof carried out over it, a little flatter
            yo, zo = Y(ob + 0.12), eav + 0.03
            yi = Y(lean(eav) - 0.75)
            zi = eav + 0.08 + 0.75 * k + 0.012
            a, b = x0 - 0.1, x1 + 0.1
            m.poly(ROOF, [(a, yo, zo), (b, yo, zo), (b, yi, zi), (a, yi, zi)], (0, out, 2))
            for x, s in ((a, -1), (b, 1)):
                m.poly(ROOF, [(x, yo, zo), (x, yi, zi), (x, yi, zi - 0.3), (x, yo, zo - 0.07)], (s, 0, 0))
            m.poly(PAINT, [(a, yo, zo - 0.12), (b, yo, zo - 0.12), (b, yo, zo), (a, yo, zo)], (0, out, 0), WHITE)
            m.poly(PAINT, [(a, yo, zo - 0.12), (b, yo, zo - 0.12), (b, Y(lean(eav)), zo - 0.12), (a, Y(lean(eav)), zo - 0.12)], (0, 0, -1), WHITE)
            tile_ends(m, (a, yo), (b, yo), zo + 0.0, (0, out))
            rail(m, a, b, yo + out * 0.01, zo - 0.03, DARK, side)
        if not FAR:
            for x in joints:
                g = 0.012
                m.poly(PAINT, [(x - 0.02, Y(lean(brk) + g), brk), (x + 0.02, Y(lean(brk) + g), brk), (x + 0.02, Y(lean(zs) + g), zs), (x - 0.02, Y(lean(zs) + g), zs)], (0, out, 0.3), DARK)
    for s, at in (("l", -h), ("r", h)):
        for c, w, l, o in side_win:
            F = face(s, at)
            hd = head - 0.02
            if not FAR:
                obox(m, PAINT, F, c - w / 2 - 0.06, c + w / 2 + 0.06, -0.55, 0.02, sill - 0.04, hd + 0.07, WHITE, "n")
            casement(m, s, at, c, sill, w, hd - sill, o, l, -0.025, None, 0.34)
    # roof
    over = 0.1
    hh = h - inset
    hip(m, -hh, hh, inset, D - inset, eav, zr, over, hipin, white=False, t=0.1)
    z = eav - over * k + 0.1
    p, q = hh + over, inset - over
    for a, b, o in (((-p, q), (p, q), (0, -1)), ((-p, D - q), (p, D - q), (0, 1)), ((-p, q), (-p, D - q), (-1, 0)), ((p, q), (p, D - q), (1, 0))):
        tile_ends(m, a, b, z, o)
    if not FAR:
        # half-round ridge and hip tiles, one by one
        r0, r1 = (-hh + hipin, D / 2, zr + 0.1), (hh - hipin, D / 2, zr + 0.1)
        for c, r in ((r0, r1), ((-p, q, z), r0), ((-p, D - q, z), r0), ((p, q, z), r1), ((p, D - q, z), r1)):
            L = math.dist(c, r)
            n = max(1, round(L / 0.45))
            for i in range(n):
                f, g = i / n, (i + 0.9) / n
                P = lambda t: tuple(c[j] + (r[j] - c[j]) * t for j in range(3))
                strip(m, ROOF, P(f), P(g), 0.13, 0.085)


def brick_box(m, h, D, z1, front, back, left, right, z0=-1.5):
    """Ground floor with openings: windows [x, sill, width, height, lights, opens], doors [x, style]."""
    for side, at, u0, u1, (wins, doors) in (("f", 0.0, -h, h, front), ("b", D, -h, h, back), ("l", -h, 0.0, D, left), ("r", h, 0.0, D, right)):
        holes = [(c - w / 2, c + w / 2, z, z + hh) for c, z, w, hh, l, o in wins]
        holes += [(e[0] - 0.52, e[0] + 0.52, 0.06, 2.24) for e in doors]
        pane(m, BRICK, side, at, u0, u1, z0, z1, holes, 0.1)
        for c, z, w, hh, l, o in wins:
            casement(m, side, at, c, z, w, hh, o, l)
            if not FAR:
                # a soldier course over the opening, a finger proud
                obox(m, BRICK, face(side, at), c - w / 2 - 0.08, c + w / 2 + 0.08, 0, 0.012, z + hh, z + hh + 0.21)
        for e in doors:
            if e[1] == "open":
                passage(m, side, at, e[0])
            else:
                leaf(m, side, at, e[0], e[1], part=e[2] if len(e) > 2 else DOOR, fr=e[3] if len(e) > 3 else FRAME)


def passage(m, side, at, c, deep=3.2):
    """An open way through the row: brick sides in shade (part 3), dark at the far end."""
    F, N = face(side, at), NRM[side]
    if FAR:
        quad(m, PAINT, F, N, c - 0.5, c + 0.5, 0.0, 2.24, 0.02, DARK)
        return
    for u, s in ((c - 0.52, 1), (c + 0.52, -1)):
        (xa, ya), (xb, yb) = F(u, -0.1), F(u, -deep)
        m.poly(BRICK, [(xa, ya, 0.06), (xb, yb, 0.06), (xb, yb, 2.24), (xa, ya, 2.24)], (s, 0, 0), 3)
    for z, s, p in ((0.06, 1, DARK), (2.24, -1, DARK)):
        (xa, ya), (xb, yb), (xc, yc), (xd, yd) = F(c - 0.52, -0.1), F(c + 0.52, -0.1), F(c + 0.52, -deep), F(c - 0.52, -deep)
        m.poly(PAINT, [(xa, ya, z), (xb, yb, z), (xc, yc, z), (xd, yd, z)], (0, 0, s), p)
    quad(m, PAINT, F, N, c - 0.52, c + 0.52, 0.06, 2.24, -deep, DARK)


def dress(m, **own):
    """Every face of a material gets a part number of its own, for the colours of just this house in the shader."""
    raw, add = m.poly, {"HUNG": 0, "ROOF": 0, "BRICK": 0, **own}
    mats = {HUNG: add["HUNG"], ROOF: add["ROOF"]}

    def poly(mat, pts, out, part=0):
        if mat == BRICK and part == 0:
            part = add["BRICK"]
        raw(mat, pts, out, part + mats.get(mat, 0))
    m.poly = poly


def house_b(m, W=15.4, D=7.9):
    """The pair behind the green: four windows on each floor of its front, the upper ones in one long band, doors in the end walls."""
    h = W / 2
    dress(m, HUNG=3, ROOF=3)
    xs = (-4.5, -1.47, 1.47, 4.5)
    end = ([(1.0, 1.2, 0.55, 1.0, 1, (0,)), (6.95, 1.2, 0.55, 1.0, 1, (0,))], [(2.9, "half"), (5.05, "half")])
    brick_box(m, h, D, 2.52,
              ([(x, 0.95, 1.82, 1.25, 3, (1,)) for x in xs], []),
              ([(s * 5.4, 0.95, 1.82, 1.25, 3, (1,)) for s in (-1, 1)] + [(s * 1.3, 1.15, 1.0, 1.05, 2, (0,)) for s in (-1, 1)], []), end, end)
    mansard(m, h, D, 2.52, 4.72, 6.6, 3.95, 3.55, 4.6,
            [(-5.47, 5.47, [(x, 1.82, 3, (1,)) for x in xs])],
            [(s * 3.9 - 2.3, s * 3.9 + 2.3, [(s * 3.9 - 1.2, 1.5, 3, (1,)), (s * 3.9 + 1.35, 1.1, 2, (0,))]) for s in (-1, 1)],
            [(5.75, 1.6, 3, (0, 2))], (-5.5, 0.0, 5.5), fine=1)
    for s in (-1, 1):
        stack(m, s * 1.93, D / 2 + 0.05, 6.1, 7.22, pots=0, old=1)
        if not FAR:
            # flat hoods over the two doors of each end wall
            F = face("l" if s < 0 else "r", s * h)
            for u in (2.9, 5.05):
                obox(m, PAINT, F, u - 0.7, u + 0.7, 0, 0.7, 2.34, 2.43, WHITE)
    aerial(m, -2.15, D / 2 + 0.05, 7.2, 8.05, -1)
    if not FAR:
        m.box(PAINT, -1.42, -1.38, D / 2 + 0.05, D / 2 + 0.09, 6.6, 8.2, FELT, "u")
        m.box(PAINT, -1.415, -1.385, D / 2 + 0.055, D / 2 + 0.085, 8.2, 9.75, WHITE, "u")
        # the band under the tiles is white on the left half only
        m.box(PAINT, 0.3, h + 0.15, -0.16, -0.13, 2.43, 2.56, DARK)
    round_pipe(m, 0.32, 0, 0, 2.5, DARK)
    round_pipe(m, h - 0.25, 0, 0, 2.5, DARK)


def house_a(m, W=27.2, D=7.6):
    """The row on the curve, as Street View of 2012 shows it: an open passage in the middle, five windows of three widths in one
    tile-hung band over it, a window of four lights towards either end. The right end, with two front doors (brown wood, white)
    and a window between them, is one house: no joint and no pipe parts it."""
    h = W / 2
    dress(m, HUNG=5, ROOF=4, BRICK=2)
    wins = [(-9.3, 0.92, 1.85, 1.46, 3, (0, 2)), (-2.55, 0.92, 1.85, 1.46, 3, (0, 2)), (2.55, 0.92, 1.85, 1.46, 3, (0, 2)), (9.3, 0.92, 1.8, 1.46, 3, (0, 1, 2))]
    doors = [(-11.95, "wood", DOOR, DOOR), (-5.95, "tall", WHITE), (0.0, "open"), (6.05, "two", DOOR, DOOR), (12.0, "arch", WHITE)]
    back = ([(s * x, 0.95, 1.6, 1.2, 3, (1,)) for s in (-1, 1) for x in (3.0, 9.6)], [(s * x, "half", WHITE) for s in (-1, 1) for x in (5.4, 12.0)])
    left = ([(1.75, 1.0, 0.62, 1.35, 1, (0,)), (5.95, 1.0, 0.62, 1.35, 1, (0,))], [])
    brick_box(m, h, D, 2.56, (wins, doors), back, left, ([], []))
    band = [(-4.6, 0.95, 2, ()), (-2.3, 1.78, 3, (0, 2)), (0.0, 0.95, 2, ()), (2.3, 1.78, 3, ()), (4.6, 0.95, 1, (0,))]
    mansard(m, h, D, 2.56, 4.98, 7.0, 3.55, 3.62, 4.86,
            [(-11.3, -8.4, [(-9.85, 2.75, 4, (0, 1, 3))]), (-5.15, 5.15, band), (8.4, 11.3, [(9.85, 2.75, 4, (1, 3))])],
            [(s * x - 2.4, s * x + 2.4, [(s * x - 1.2, 1.6, 3, (1,)), (s * x + 1.4, 1.1, 2, (0,))]) for s, x in ((-1, 9.6), (-1, 3.2), (1, 3.2), (1, 9.6))],
            [(5.75, 1.6, 3, (0, 2))], (-5.2, 5.2), fine=1)
    for i, x in enumerate((-8.3, -2.1, 8.6)):
        stack(m, x, D / 2 + 0.15, 6.4, 7.62, 0.98, 0.62, 0, 1)
        if i != 1:
            aerial(m, x + 0.05, D / 2 + 0.15, 7.6, 8.75, 1)
    # the lean-to of brown boards along the right end wall, with its pale flat roof
    x0, x1, y0, y1, z1 = h, h + 2.0, 0.12, 6.6, 2.12
    if FAR:
        m.box(PAINT, x0, x1, y0, y1, -1.2, z1, POT, "lu")
        m.box(PAINT, x0, x1 + 0.1, y0 - 0.12, y1 + 0.1, z1, z1 + 0.09, CONC, "l")
    else:
        m.box(PAINT, x0, x1, y0 + 0.02, y1, -1.2, z1, DARK, "lut")
        n = 14
        for i in range(n):
            a = x0 + (x1 - x0) * i / n
            m.box(PAINT, a + 0.014, a + (x1 - x0) / n - 0.014, y0, y0 + 0.03, -1.2, z1, POT, "bt")
        n = 40
        for i in range(n):
            a = y0 + (y1 - y0) * i / n
            m.box(PAINT, x1 - 0.01, x1 + 0.02, a + 0.014, a + (y1 - y0) / n - 0.014, -1.2, z1, POT, "ltu")
        m.box(PAINT, x0, x1 + 0.14, y0 - 0.16, y1 + 0.1, z1, z1 + 0.09, CONC, "l")
        # the band under the tiles is dark along the last house on the right
        m.box(PAINT, 5.2, h + 0.16, -0.165, -0.13, 2.47, 2.6, DARK)
        m.box(PAINT, h + 0.13, h + 0.165, -0.16, D + 0.16, 2.47, 2.6, DARK)
        m.box(PAINT, -3.24, -3.16, D / 2 + 0.3, D / 2 + 0.38, 6.8, 7.5, DARK, "u")      # a flue
        # new red tiles where the roof was mended
        k = (7.0 - 4.98) / (D / 2 - 0.42)
        for x, y in ((3.1, 1.1), (6.7, 1.0), (2.2, 2.9), (4.2, 3.0), (6.9, 2.95), (0.7, 1.05)):
            z = 4.98 + k * (y - 0.42) + 0.118
            m.poly(PAINT, [(x, y, z), (x + 0.42, y, z), (x + 0.42, y + 0.24, z + 0.24 * k), (x, y + 0.24, z + 0.24 * k)], (0, -1, 2), 5)
    for x in (-13.1, 13.1):
        round_pipe(m, x, 0, 0, 2.52, DARK)

try:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for nm, fn in (("sa", house_a), ("sb", house_b)):
        for far in (False, True):
            FAR = far
            m = M(nm)
            fn(m)
            emit(m, nm + ("_far" if far else ""))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_materials="EXPORT", export_image_format="NONE", export_apply=True)
    log.append("DONE")
except Exception:
    log.append(traceback.format_exc())
open(LOG, "w").write("\n".join(log) + "\n")
