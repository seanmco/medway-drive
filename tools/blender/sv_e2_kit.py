# Extra parts for the far half of Rochester High Street (sv_east2.py), on top of rc_kit.py.
#
# terrace() lays a whole building on its mapped outline: a front block of the right height with real windows, and
# the rest of the outline as a lower rear wing. shop() is a shopfront with square, round-headed or open bays.
import math
import rc_kit as K
from rc_kit import Frame, Op, body, roof

WHITE, STONE, IRON, GOLD = "#ecebe4", "#d9d2bf", "#1b1c1e", "#b8944e"
GREYROOF = "#4a4d50"


def back(F, x, y):
    g = F.game(x, y, 0)
    return (g[0], g[2])


def spread(n, W, x0=0.0, m=None):
    """n window centres over a front W wide from x0; m = the distance of the outer ones from the ends."""
    if n == 1:
        return [x0 + W / 2]
    if m is None:
        return [x0 + (i + 0.5) * W / n for i in range(n)]
    return [x0 + m + i * (W - 2 * m) / (n - 1) for i in range(n)]


def lintel(F, o, col, h=0.28, splay=0.12, out=0.03, key=False):
    """A flat arch over a window, wider at the top."""
    if K.FAR:
        return
    z0, z1 = o.top, o.top + h
    F.f(col, [(o.x0, -out, z0), (o.x1, -out, z0), (o.x1 + splay, -out, z1), (o.x0 - splay, -out, z1)])
    F.f(col, [(o.x0 - splay, -out, z1), (o.x1 + splay, -out, z1), (o.x1 + splay, 0, z1), (o.x0 - splay, 0, z1)])
    if key:
        F.box(col, o.cx - 0.12, o.cx + 0.12, z0 - 0.03, z1 + 0.12, out + 0.06)


def windows(F, mat, x0, x1, z0, z1, rows, t=0.14, col=WHITE, sill=STONE, reveal=None, more=()):
    """A wall with rows of sashes. A row is a dict: z, h, at (centres), w, nx, nz, and optionally arch, rise, lint
    (lintel colour), key, col, sill, head (band round an arched head)."""
    todo = []
    for r in rows:
        for c in r["at"]:
            todo.append((Op(c, r["w"], r["z"], r["h"], r.get("arch", ""), r.get("rise", 0)), r))
    F.wall(mat, x0, x1, z0, z1, [o for o, _ in todo] + list(more), t=t, reveal=reveal)
    for o, r in todo:
        F.sash(o, r.get("col", col), r.get("nx", 1), r.get("nz", 3), r.get("sill", sill), t=t)
        if r.get("lint"):
            lintel(F, o, r["lint"], r.get("lh", 0.28), r.get("splay", 0.12), key=r.get("key", False))
        if r.get("head"):
            F.arch_band(r["head"], o, r.get("hw", 0.2), 0.03, foot=False)
        if r.get("surround"):
            c, w = r["surround"], 0.14
            F.box(c, o.x0 - w, o.x0, o.z0, o.z1, 0.04, 0, "FLR")
            F.box(c, o.x1, o.x1 + w, o.z0, o.z1, 0.04, 0, "FLR")
            F.box(c, o.x0 - w, o.x1 + w, o.z1, o.z1 + w, 0.04, 0)
    return [o for o, _ in todo]


def _clip(poly, D):
    """The part of a ring (frame coordinates) with y >= D."""
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if a[1] >= D:
            out.append(a)
        if (a[1] < D) != (b[1] < D):
            t = (D - a[1]) / (b[1] - a[1])
            out.append((a[0] + (b[0] - a[0]) * t, D))
    return out


def shell(ring, p, q, Y, E, mat, D=9.0, rear=5.4, L=None, R=None, base=1.6, rmat=None, top=("ch_slate", "hip", 1.3), over=0.0, cap=GREYROOF, wall=None, xs=None, roof0=0.0):
    """Everything of a building but its street wall. Returns the front's Frame and the front block's corners."""
    K.REAR = None
    c = (sum(v[0] for v in ring) / len(ring), sum(v[1] for v in ring) / len(ring))
    F = Frame(p, q, c, Y)
    loc = [F.loc(v) for v in ring]
    if xs is None:
        hit = []
        for i in range(len(loc)):
            a, b = loc[i], loc[(i + 1) % len(loc)]
            if (a[1] < D) != (b[1] < D):
                hit.append(a[0] + (b[0] - a[0]) * (D - a[1]) / (b[1] - a[1]))
        xs = (min(hit), max(hit)) if len(hit) > 1 else (0.0, F.W)
    quad = [back(F, 0, 0), back(F, F.W, 0), back(F, xs[1], D), back(F, xs[0], D)]
    ed = {}
    if L:
        ed[(quad[0], quad[3])] = L
    if R:
        ed[(quad[1], quad[2])] = R
    body(mat, quad, Y - base, Y + E, skip=[(quad[0], quad[1])], edges=ed, cap=cap if top is None else None)
    if rear:
        rest = _clip(loc, D)
        if len(rest) > 2:
            g = [back(F, *v) for v in rest]
            g = [v for i, v in enumerate(g) if math.hypot(v[0] - g[i - 1][0], v[1] - g[i - 1][1]) > 0.05]
            sk = []
            for i in range(len(g)):
                a, b = g[i], g[(i + 1) % len(g)]
                if abs(F.loc(a)[1] - D) < 0.02 and abs(F.loc(b)[1] - D) < 0.02:
                    sk.append((a, b))
            body(rmat or mat, g, Y - base, Y + rear, skip=sk, cap=cap)
    if top:
        rq = quad if not roof0 else [back(F, 0, roof0), back(F, F.W, roof0), quad[2], quad[3]]
        roof(top[0], wall or mat, rq, Y + E, top[2], top[1], over)
    return F, quad


def parapet(F, mat, E, h=0.5, cope=STONE, x0=0.0, x1=None):
    x1 = F.W if x1 is None else x1
    F.box(mat, x0, x1, E, E + h, 0.0, 0.26, "FKLRT", always=True)
    F.box(cope, x0, x1, E + h, E + h + 0.08, 0.05, 0.31, "FKLRTB", always=True)


def shop(F, x0, x1, top, col, fascia, parts, text="", ink="#e8d9a8", riser=0.55, fh=0.5, size=0.26, back="#5a5148",
         trim=None, cornice=None, goods=None, lights=0, base=-0.7, dcol=None, bcol=None, tcol=None, con=None, pil=0.22, heads=None, show=None, wcol=None):
    """A shopfront. show = what stands in the windows (see show()), wcol = colour of the window frames. parts, left to right: ("w", width[, bars]) window, ("a", width) round-headed window, ("s", width)
    window with a gently curved head, ("d", width[, colour]) door, ("e", width[, colour]) door under a round head, ("p", width) blank panel,
    ("o", width) dark open lobby. bcol = the wall under the windows, con = colour of scrolled end brackets."""
    trim, cornice, dcol, bcol = trim or col, cornice or col, dcol or col, bcol or col
    ct = 0.15
    zf = top - ct - fh
    room = (x1 - x0) - pil * (len(parts) + 1)
    tot = float(sum(p[1] for p in parts))
    x, ops = x0 + pil, []
    for p in parts:
        w = p[1] / tot * room
        H = zf - 0.07
        c = x + w / 2
        k = p[0]
        if k == "w":
            o = Op(c, w, riser, H - riser)
        elif k == "a":
            r = min(w / 2, 0.75)
            o = Op(c, w, riser, H - riser - w / 2, "round") if w < 1.6 else Op(c, w, riser, H - riser - r, "seg", r)
        elif k == "s":
            o = Op(c, w, riser, H - riser - 0.32, "seg", 0.32)
        elif k == "e":
            o = Op(c, w, 0.02, H - w / 2 - 0.02, "round")
        else:
            o = Op(c, w, 0.02, H - 0.02)
        ops.append((k, o, p))
        x += w + pil
    F.wall(col, x0, x1, base, top - ct, [o for k, o, _ in ops if k != "p"], t=0.1)
    for k, o, p in ops:
        if k in "was":
            display(F, o, 0.1, back, goods, show)
            F.frame(o, wcol or trim, 0.1, 0.06, 0.05)
            if heads and k == "a" and not K.FAR:    # painted panel in the round top
                F.f(heads[ops.index((k, o, p)) % len(heads)], [(o.x0, 0.085, o.z1 - 0.3), (o.x1, 0.085, o.z1 - 0.3), (o.x1, 0.085, o.z1)] + [(a, 0.085, b) for a, b in o.curve()[1:-1]] + [(o.x0, 0.085, o.z1)])
            n = p[2] if len(p) > 2 else max(0, int(round(o.w / 1.15)) - 1)
            F.bars(o, wcol or trim, 0.1, n, 0, 0.055, 0.045)
            if lights:
                z = o.z0 + (o.z1 - o.z0) * 0.76
                F.rect(wcol or trim, o.x0, o.x1, z - 0.03, z + 0.03, 0.05)
                if lights > 1 and not K.FAR:
                    m = max(2, int(o.w / 0.42))
                    for i in range(1, m):
                        xx = o.x0 + o.w * i / m
                        F.rect(wcol or trim, xx - 0.018, xx + 0.018, z, o.z1, 0.05)
            F.box(trim, o.x0 - 0.05, o.x1 + 0.05, o.z0 - 0.07, o.z0, 0.07, 0, "FLRT")
            if bcol != col and not K.FAR:
                F.rect(bcol, o.x0 - 0.04, o.x1 + 0.04, base, o.z0 - 0.07, -0.012)
            F.box(bcol, o.x0 + 0.08, o.x1 - 0.08, 0.14, riser - 0.14, 0.03, 0, "FLRT")
        elif k in "de":
            H = o.z1 - o.z0
            F.door(o, p[2] if len(p) > 2 else dcol, 0.1, glazed=0.6, light=max(0.0, H - 2.15) if k == "d" else 0.0)
            F.box("#b7b2a4", o.x0 - 0.05, o.x1 + 0.05, -0.3, 0.02, 0.12, 0.1, "FLRT")
        elif k == "o" and not K.FAR:
            I = lambda c: ("rc_inside", c)
            y1 = 1.1
            F.rect(I("#3a342e"), o.x0, o.x1, o.z0, o.z1, y1)
            F.f(I("#4a443c"), [(o.x0, 0.1, o.z0), (o.x0, y1, o.z0), (o.x0, y1, o.z1), (o.x0, 0.1, o.z1)])
            F.f(I("#4a443c"), [(o.x1, y1, o.z0), (o.x1, 0.1, o.z0), (o.x1, 0.1, o.z1), (o.x1, y1, o.z1)])
            F.f(I("#6a645a"), [(o.x0, 0.1, o.z1), (o.x0, y1, o.z1), (o.x1, y1, o.z1), (o.x1, 0.1, o.z1)])
            F.f("#8a857a", [(o.x0, 0.0, 0.03), (o.x1, 0.0, 0.03), (o.x1, y1, 0.03), (o.x0, y1, 0.03)])
            m = min(1.0, o.w * 0.7)
            d = Op(o.cx, m, 0.04, 2.1)
            F.door(d, dcol, y1 - 0.02, glazed=0.65)
    xs = [x0] + [o.x1 for _, o, _ in ops]
    for a in xs:
        F.box(trim, a + 0.02, a + pil - 0.02, base, zf, 0.07, 0, "FLR")
        F.box(trim, a if a <= x0 else a - 0.01, a + pil + 0.01, zf - 0.18, zf, 0.12)
    F.box(fascia, x0, x1, zf, top - ct, 0.12, 0, always=True)
    F.box(cornice, x0 - 0.02, x1 + 0.02, top - ct, top, 0.3, 0, always=True)
    F.box(cornice, x0, x1, top - ct - 0.07, top - ct, 0.2, 0, "FLRB")
    if con:
        for a in (x0, x1 - 0.22):
            F.box(con, a, a + 0.22, zf - 0.12, top - 0.02, 0.32)
            F.box(con, a + 0.03, a + 0.19, zf - 0.34, zf - 0.12, 0.2)
    if text:
        F.text(text, (x0 + x1) / 2, zf + fh / 2 - 0.02, 0.135, size, ink, (x1 - x0) * 0.8)
    return zf


def display(F, o, y, back="#5a5148", goods=None, kind=None):
    """What is seen through a shop window: "table" (cafe, pub), "cards" (agents), "blind" (clinics), "clothes", "bottles",
    "loaves", "meat", "seats" (hair, nails), "flowers", "empty"; anything else is shelves of mixed goods."""
    if K.FAR:
        return
    if kind in (None, "goods"):
        return F.display(o, y, back, goods)
    R = K.rng
    goods = goods or ["#a84a3c", "#d8c48a", "#5a7f8c", "#e6e0d2", "#6f8a52", "#c98a3a"]
    I = lambda c: ("rc_inside", c)
    a, b, x0, x1, z0, z1 = y + 0.02, y + 0.95, o.x0, o.x1, o.z0, o.top
    F.f(I(back), [(x0, b, z0), (x1, b, z0), (x1, b, z1), (x0, b, z1)])
    F.f(I("#6f675b"), [(x0, a, z0 + 0.01), (x1, a, z0 + 0.01), (x1, b, z0 + 0.01), (x0, b, z0 + 0.01)])
    F.f(I("#d8d2c4"), [(x0, b, z1), (x1, b, z1), (x1, a, z1), (x0, a, z1)])
    F.f(I(back), [(x0, a, z0), (x0, b, z0), (x0, b, z1), (x0, a, z1)])
    F.f(I(back), [(x1, b, z0), (x1, a, z0), (x1, a, z1), (x1, b, z1)])
    W, H = x1 - x0, z1 - z0
    bx = lambda c, xa, xb, za, zb, ya, yb, faces="FLRT": F.box(I(c), max(xa, x0 + 0.01), min(xb, x1 - 0.01), za, zb, -ya, yb, faces)
    def each(step, edge=0.1):
        n = max(1, int(round((W - 2 * edge) / step)))
        return [x0 + edge + (i + 0.5) * (W - 2 * edge) / n for i in range(n)]
    if kind == "table":
        wood = R.choice(["#5a3a24", "#6b4a30", "#3c2a1e"])
        bx("#4a3626", x0, x1, z0, z0 + H * 0.42, b - 0.03, b)              # panelling along the back wall
        for x in each(1.35):
            t = z0 + 0.24
            bx(wood, x - 0.3, x + 0.3, t, t + 0.04, a + 0.2, a + 0.65, "FLRTB")
            bx("#2c2420", x - 0.03, x + 0.03, z0, t, a + 0.4, a + 0.45)
            for s in (-1, 1):
                bx(wood, x + s * 0.44 - 0.025, x + s * 0.44 + 0.025, z0, z0 + 0.5, a + 0.28, a + 0.58)
            bx("#e8e4da", x - 0.05, x + 0.05, t + 0.04, t + 0.15, a + 0.35, a + 0.43)
            F.beam(I("#1c1a18"), (x, b - 0.45, z1), (x, b - 0.45, z1 - 0.32), 0.015)
            F.blob(I("#f4d9a0"), x, b - 0.45, z1 - 0.4, 0.09)
        bx("#8a6a48", x0 + W * 0.3, x0 + W * 0.62, z0 + H * 0.55, z0 + H * 0.8, b - 0.02, b, "F")
    elif kind == "cards":
        xs = each(0.5, 0.08)
        rows = 3 if H > 1.5 else 2
        for j in range(rows):
            z = z0 + H * (0.16 + 0.27 * j)
            for x in xs:
                bx("#f1f0ec", x - 0.17, x + 0.17, z, z + 0.3, a + 0.14, a + 0.15, "FT")
                F.rect(I(R.choice(["#9db4c4", "#b9a68c", "#a8b59a", "#c4b8a8", "#8fa0ae"])), x - 0.14, x + 0.14, z + 0.12, z + 0.27, a + 0.135)
        bx("#7d8286", x0 + W * 0.12, x1 - W * 0.12, z0, z0 + 0.1, b - 0.35, b)
    elif kind == "blind":
        n = max(4, int(W / 0.13))
        for i in range(n):
            x = x0 + (i + 0.5) * W / n
            F.rect(I("#d5dad9" if i % 2 else "#c6cdcd"), x - 0.055, x + 0.055, z0 + 0.02, z1 - 0.05, a + 0.05)
    elif kind == "clothes":
        for x in each(0.72):
            c, d = R.choice(goods), R.choice(goods)
            yy, t = a + 0.35, z0 + 0.12
            F.cyl(I("#3c3a38"), x, yy, z0 + 0.01, t + 0.3, 0.02, n=4, cap=False)
            F.cyl(I(d), x, yy, t + 0.18, t + 0.68, 0.2, 0.12, 7)
            F.cyl(I(c), x, yy, t + 0.68, t + 1.08, 0.12, 0.19, 7)
            F.cyl(I("#d9cfc0"), x, yy, t + 1.08, t + 1.18, 0.05, 0.05, 5)
        bx("#8a8174", x0 + 0.1, x1 - 0.1, z0 + H * 0.72, z0 + H * 0.75, b - 0.12, b - 0.08)
        for i in range(int(W / 0.16)):
            x = x0 + 0.15 + i * 0.16
            if x < x1 - 0.15 and R.random() < 0.85:
                bx(R.choice(goods), x - 0.06, x + 0.06, z0 + H * 0.36, z0 + H * 0.72, b - 0.16, b - 0.02)
    elif kind == "bottles":
        for j in range(3):
            z = z0 + 0.03 + j * H * 0.3
            bx("#8c6c48", x0, x1, z - 0.03, z, b - 0.4, b, "FTB")
            for x in each(0.15, 0.06):
                if R.random() < 0.88:
                    h, c = R.uniform(0.17, 0.27), R.choice(goods)
                    F.cyl(I(c), x, b - 0.28, z, z + h, 0.045, 0.045, 5)
                    F.cyl(I(c), x, b - 0.28, z + h, z + h + 0.08, 0.018, 0.018, 4)
    elif kind == "loaves":
        for j in range(2):
            z = z0 + 0.12 + j * H * 0.36
            bx("#a07a4c", x0 + 0.05, x1 - 0.05, z - 0.06, z, a + 0.2 + 0.2 * j, b, "FTB")
            for x in each(0.24, 0.12):
                F.blob(I(R.choice(goods)), x, a + 0.36 + 0.2 * j, z + 0.05, R.uniform(0.08, 0.12))
    elif kind == "meat":
        bx("#d9dddd", x0 + 0.04, x1 - 0.04, z0, z0 + 0.22, a + 0.12, b)
        for x in each(0.42, 0.06):
            bx("#f2f2ee", x - 0.18, x + 0.18, z0 + 0.22, z0 + 0.25, a + 0.18, a + 0.6)
            for k in (-0.09, 0.0, 0.09):
                bx(R.choice(goods), x + k - 0.035, x + k + 0.035, z0 + 0.25, z0 + 0.3, a + 0.24, a + 0.54)
        bx("#c9d2d2", x0, x1, z0 + H * 0.5, z1, b - 0.02, b, "F")
    elif kind == "seats":
        for x in each(0.95):
            bx("#b9c6ca", x - 0.24, x + 0.24, z0 + H * 0.3, z0 + H * 0.8, b - 0.03, b, "F")
            bx("#24262a", x - 0.2, x + 0.2, z0 + 0.14, z0 + 0.24, a + 0.25, a + 0.6)
            bx("#24262a", x - 0.2, x + 0.2, z0 + 0.24, z0 + 0.66, a + 0.22, a + 0.29)
            F.cyl(I("#a8adb0"), x, a + 0.42, z0, z0 + 0.14, 0.05, n=6)
    elif kind == "flowers":
        for j in range(3):
            for x in each(0.21, 0.08):
                F.blob(I(R.choice(goods)), x, a + 0.2 + 0.2 * j, z0 + 0.16 + 0.24 * j + R.uniform(-0.04, 0.04), R.uniform(0.08, 0.13))
        for x in each(0.3, 0.05):                      # a garland along the top
            F.blob(I(R.choice(["#c8562c", "#d8843a", "#a83a2c"])), x, a + 0.12, z1 - 0.14 + R.uniform(-0.04, 0.04), 0.1)
    F.pane("rc_clear", o, y)


def canted(F, x, w, z, h, out, c, col, nx=(1, 3, 1), top=0.3, arch=False, fan=False, tint=(), curtain=None, lit=False, head=0.14, foot=0.14):
    """A bay with slanted sides: w wide on the wall, c along the wall for each slanted side. nx = lights in left, middle and
    right face, top = share of the height for the small top lights (round-headed with arch, a half-round one with fan)."""
    P = [(x - w / 2, 0.0), (x - w / 2 + c, -out), (x + w / 2 - c, -out), (x + w / 2, 0.0)]
    def slab(g, z0, z1, mat):
        q = [(P[0][0] - g, 0.0), (P[1][0] - g * 0.6, -out - g), (P[2][0] + g * 0.6, -out - g), (P[3][0] + g, 0.0)]
        for i in range(3):
            F.f(mat, [(*q[i], z0), (*q[i + 1], z0), (*q[i + 1], z1), (*q[i], z1)])
        F.f(mat, [(*p, z1) for p in q])
        F.f(mat, [(*p, z0) for p in reversed(q)])
    if foot:
        slab(0.07, z - foot, z, col)
    if head:
        slab(0.1, z + h, z + h + head, col)
    g = ("rc_glass", "#ffb060" if lit else "#000000")
    zt = z + h * (1 - top)
    for i in range(3):
        (ax, ay), (bx, by) = P[i], P[i + 1]
        L = math.hypot(bx - ax, by - ay)
        n = ((by - ay) / L, -(bx - ax) / L)              # outwards, towards the street
        pt = lambda t, zz, e=0.0: (ax + (bx - ax) * t + n[0] * e, ay + (by - ay) * t + n[1] * e, zz)
        q = lambda m, t0, t1, z0, z1, e: F.f(m, [pt(t0, z0, e), pt(t1, z0, e), pt(t1, z1, e), pt(t0, z1, e)])
        q(g, 0, 1, z, z + h, 0.0)
        if K.FAR:
            continue
        if curtain and not arch:
            q(col, 0, 1, (z + zt) / 2 - 0.02, (z + zt) / 2 + 0.02, 0.034)
        if curtain:
            q(curtain, 0.05, 0.34 if i == 1 else 0.5, z, zt, 0.006)
            q(curtain, 0.66 if i == 1 else 0.6, 0.95, z, zt, 0.006)
        k = nx[i]
        for j in range(k + 1):
            t, hw = j / k, (0.05 if j in (0, k) else 0.03) / L
            q(col, max(0, t - hw), min(1, t + hw), z, z + h, 0.03)
        if top:
            hh = 0.035
            q(col, 0, 1, zt - hh, zt + hh, 0.034)
        for zz in (z + 0.03, z + h - 0.03):
            q(col, 0, 1, zz - 0.035, zz + 0.035, 0.034)
        if arch:                                       # white corners that leave a round head in every light
            for j in range(k):
                t0, t1 = j / k + 0.04 / L, (j + 1) / k - 0.04 / L
                r = (t1 - t0) * L / 2
                r2 = min(r, h * 0.45)
                p = [((t0 + t1) / 2 - r / L * math.cos(math.pi * m / 8), z + h - r2 - 0.05 + r2 * math.sin(math.pi * m / 8)) for m in range(9)]
                for (ta, za), (tb, zb) in zip(p, p[1:]):
                    F.f(col, [pt(ta, za, 0.028), pt(tb, zb, 0.028), pt(tb, z + h, 0.028), pt(ta, z + h, 0.028)])
        if fan and i == 1:
            q(col, 0, 1, zt, z + h, 0.025)
            r, zc = min(L * 0.27, h * top - 0.12), zt + 0.05
            m = 10
            p = [(0.5 + r / L * math.cos(math.pi * s / m), zc + r * math.sin(math.pi * s / m)) for s in range(m + 1)]
            F.f("#aebbc2", [pt(t, zz, 0.045) for t, zz in p])
            for s in (2, 5, 8):
                F.beam(col, pt(0.5, zc, 0.05), pt(*p[s], 0.05), 0.03, 0.02)
            for s in range(m):
                F.beam(col, pt(*p[s], 0.05), pt(*p[s + 1], 0.05), 0.05, 0.03)
        elif tint and i != 1:
            for j in range(2):
                q(tint[(i + j) % len(tint)], 0.12 + 0.4 * j, 0.46 + 0.4 * j, zt + 0.07, z + h - 0.1, 0.02)


def courses(F, x0, x1, z0, z1, ops=(), step=0.2, col="#7e3a26"):
    """Shadow lines between rows of hung tiles, broken at the windows."""
    if K.FAR:
        return
    z = z0 + step
    while z < z1 - 0.05:
        x = x0
        for a, b in sorted((o.x0 - 0.12, o.x1 + 0.12) for o in ops if o.z0 - 0.12 < z < o.top + 0.06) + [(x1, x1)]:
            if a - x > 0.02:
                F.rect(col, x, a, z, z + 0.022, -0.012)
            x = max(x, b)
        z += step


def awning(F, x0, x1, z, out, drop, cols, val=0.22, stripe=0.32):
    """A sun blind from the wall at height z, falling `drop` over `out` metres, with a hanging edge."""
    if K.FAR:
        F.f(cols[0], [(x0, -out, z - drop), (x1, -out, z - drop), (x1, 0, z), (x0, 0, z)])
        return
    n = max(1, int(round((x1 - x0) / stripe))) if len(cols) > 1 else 1
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        c = cols[i % len(cols)]
        F.f(c, [(a, -out, z - drop), (b, -out, z - drop), (b, 0, z), (a, 0, z)])
        v = (z - drop - val)
        F.f(c, [(a, -out, v + 0.05), ((a + b) / 2, -out, v), (b, -out, v + 0.05), (b, -out, z - drop), (a, -out, z - drop)])
    F.f("#8d8a80", [(x0, 0, z - 0.02), (x1, 0, z - 0.02), (x1, -out, z - drop - 0.02), (x0, -out, z - drop - 0.02)])
    F.f(cols[0], [(x1, -out + 0.005, z - drop), (x0, -out + 0.005, z - drop), (x0, -out + 0.005, z - drop - val * 0.7), (x1, -out + 0.005, z - drop - val * 0.7)])
    for x in (x0, x1):                      # the ends, seen from both sides
        F.f(cols[0], [(x, 0, z), (x, -out, z - drop), (x, -out, z - drop - val * 0.7), (x, 0, z - drop - val * 0.7)])
        F.f(cols[0], [(x, 0, z), (x, 0, z - drop - val * 0.7), (x, -out, z - drop - val * 0.7), (x, -out, z - drop)])


def oriel(F, x, w, z, h, out, col, nx, nz, brackets=0, bcol=None, lit=None, y=0.0, top=0.14, high=0, glass=None):
    """A window box standing out from the wall."""
    a, b = x - w / 2, x + w / 2
    f = -y + out
    F.box(col, a - 0.05, b + 0.05, z - 0.16, z, f + 0.05, y, always=True)
    F.box(col, a - 0.05, b + 0.05, z + h, z + h + top, f + 0.08, y, always=True)
    lit = K.rng.random() < 0.5 if lit is None else lit
    g = ("rc_glass", "#ffb060" if lit else "#000000")
    if glass:                               # old leaded lights: pale panes, some of them lit at night
        g = glass
    F.rect(g, a, b, z, z + h, -f)
    if glass and lit and not K.FAR:
        F.rect(("rc_glass", "#ffb060"), a + (b - a) * 0.34, b - (b - a) * 0.34, z, z + h, -f - 0.006)
    if K.FAR:
        F.box(col, a, b, z, z + h, f - 0.02, y, "LR", always=True)
        return
    F.f(g, [(a, y, z), (a, -f, z), (a, -f, z + h), (a, y, z + h)])
    F.f(g, [(b, -f, z), (b, y, z), (b, y, z + h), (b, -f, z + h)])
    for i in range(nx + 1):
        xx = a + (b - a) * i / nx
        t = 0.09 if i in (0, nx) else 0.05
        F.box(col, max(a, xx - t / 2), min(b, xx + t / 2), z, z + h, f + 0.03, -f, "FLR")
    for i in range(1, nz):
        zz = z + h * (i / nz if not high else 1 - high)
        F.box(col, a, b, zz - 0.03, zz + 0.03, f + 0.025, -f, "FTB")
    for xx in (a, b):                     # the ends: a corner post by the wall and a rail
        F.box(col, xx - 0.03, xx + 0.03, z, z + h, -y + 0.08, y)
        zz = z + h * 0.5
        F.beam(col, (xx, y, zz), (xx, -f, zz), 0.05)
    for i in range(brackets):
        xx = a + 0.12 + (b - a - 0.24) * i / max(1, brackets - 1)
        c = bcol or col
        F.box(c, xx - 0.06, xx + 0.06, z - 0.3, z - 0.16, f - 0.04, y)
        F.box(c, xx - 0.06, xx + 0.06, z - 0.52, z - 0.3, -y + (f + y) * 0.45, y)


def dormer(F, x, y, z, w, h, col=WHITE, roofm="ch_slate", kind="flat", depth=1.8, cheek=None, nx=2, nz=2):
    """A dormer standing at y: kind "flat", "gable" or "round"."""
    a, b = x - w / 2, x + w / 2
    F.box(cheek or col, a, b, z, z + h, -y, y + depth, "FLR", always=True)
    o = Op(x, w - 0.24, z + 0.1, h - 0.2)
    F.rect(("rc_glass", K.rng.choice(["#000000", "#ffb060", "#000000"])), o.x0, o.x1, o.z0, o.z1, y - 0.03)
    if not K.FAR:
        F.rect(col, a, o.x0, z, z + h, y - 0.02)
        F.rect(col, o.x1, b, z, z + h, y - 0.02)
        F.rect(col, a, b, o.z1, z + h, y - 0.02)
        F.bars(o, col, y - 0.03, nx - 1, nz - 1)
    if kind == "gable":
        r, e = w * 0.34, 0.14
        t = z + h
        F.f(roofm, [(a - e, y - e, t - 0.05), (x, y - e, t + r), (x, y + depth, t + r), (a - e, y + depth, t - 0.05)][::-1])
        F.f(roofm, [(b + e, y - e, t - 0.05), (x, y - e, t + r), (x, y + depth, t + r), (b + e, y + depth, t - 0.05)])
        F.f(col, [(a, y - 0.02, t - 0.02), (b, y - 0.02, t - 0.02), (x, y - 0.02, t + r - 0.05)])
        for s in (-1, 1):
            F.beam(col, (x + s * (w / 2 + e), y - e, t - 0.08), (x, y - e, t + r - 0.03), 0.09, 0.04)
    elif kind == "round":
        n = 6 if not K.FAR else 2
        r = 0.32
        pts = [(x - (w / 2 + 0.05) * math.cos(math.pi * i / n), z + h + r * math.sin(math.pi * i / n)) for i in range(n + 1)]
        for p, q in zip(pts, pts[1:]):
            F.f(roofm, [(p[0], y - 0.08, p[1]), (q[0], y - 0.08, q[1]), (q[0], y + depth, q[1]), (p[0], y + depth, p[1])])
        F.f(col, [(px, y - 0.02, pz) for px, pz in reversed(pts)])
        if not K.FAR:
            F.f(("rc_glass", "#000000"), [(x + (px - x) * 0.72, y - 0.035, z + h + (pz - z - h) * 0.72 - 0.02) for px, pz in reversed(pts)])
    else:
        F.box(roofm, a - 0.12, b + 0.12, z + h, z + h + 0.1, -(y - 0.15), y + depth, "FLRTB", always=True)


def bar(F, x0, z0, x1, z1, t=0.15, y=0.0, col="#1e1c1b", d=0.07, always=False):
    """A timber on the wall face y."""
    F.beam(col, (x0, y - 0.02, z0), (x1, y - 0.02, z1), t, d, always=always)


def swan(F, x, z, col="#1b1c1e"):
    """A small lamp on a bent arm over a sign."""
    if K.FAR:
        return
    F.beam(col, (x, 0, z), (x, -0.38, z + 0.14), 0.025)
    F.box("#c9a86a" if col == GOLD else col, x - 0.07, x + 0.07, z - 0.02, z + 0.13, 0.46, -0.32, "FLRTB")


def halfround(F, x, w, z, rise, mat, trim, out=0.0, shell_=False):
    """A half-round pediment on the wall head: moulded rim, blind arch, optional fan of ribs."""
    r = w / 2
    n = 14 if not K.FAR else 6
    p = [(x + r * math.cos(math.pi * i / n), z + rise * math.sin(math.pi * i / n)) for i in range(n + 1)]
    F.f(mat, [(a, -out, b) for a, b in p])
    F.f(mat, [(a, 0.28, b) for a, b in reversed(p)])
    for a, b in zip(p, p[1:]):
        F.f(trim, [(a[0], 0.28, a[1]), (b[0], 0.28, b[1]), (b[0], -out - 0.16, b[1]), (a[0], -out - 0.16, a[1])][::-1])
    if K.FAR:
        return
    for k0, k1, o in ((1.0, 0.9, 0.16), (0.84, 0.77, 0.08)):
        for a, b in zip(p, p[1:]):
            q = lambda v, k: (x + (v[0] - x) * k, z + (v[1] - z) * k)
            a0, b0, a1, b1 = q(a, k0), q(b, k0), q(a, k1), q(b, k1)
            F.f(trim, [(a0[0], -out - o, a0[1]), (b0[0], -out - o, b0[1]), (b1[0], -out - o, b1[1]), (a1[0], -out - o, a1[1])])
            F.f(trim, [(a1[0], -out - o, a1[1]), (b1[0], -out - o, b1[1]), (b1[0], -out, b1[1]), (a1[0], -out, a1[1])])
    F.box(trim, x - r, x + r, z - 0.1, z + 0.04, out + 0.14)
    if shell_:
        for i in range(9):
            t = math.pi * (i + 0.5) / 9
            F.beam(trim, (x, -out - 0.02, z + 0.1), (x + r * 0.62 * math.cos(t), -out - 0.02, z + 0.08 + rise * 0.62 * math.sin(t)), 0.09, 0.08)


def ornate(F, o, col):
    """A heavy moulded window case with a curved, crested head."""
    w = 0.2
    F.box(col, o.x0 - w, o.x0, o.z0, o.z1, 0.1, 0, "FLR")
    F.box(col, o.x1, o.x1 + w, o.z0, o.z1, 0.1, 0, "FLR")
    F.box(col, o.x0 - w - 0.08, o.x1 + w + 0.08, o.z0 - 0.16, o.z0, 0.2, 0, always=True)
    if K.FAR:
        F.box(col, o.x0 - w, o.x1 + w, o.z1, o.z1 + 0.4, 0.1, 0, always=True)
        return
    F.box(col, o.x0 - w - 0.06, o.x1 + w + 0.06, o.z1, o.z1 + 0.12, 0.16)
    h = Op(o.cx, o.w + 0.24, o.z1 + 0.12, 0.02, "seg", 0.34)
    F.f(col, [(h.x0, -0.05, h.z0), (h.x1, -0.05, h.z0)] + [(x, -0.05, z) for x, z in h.curve()])
    F.arch_band(col, h, 0.11, 0.18, foot=False)
    F.box(col, o.cx - 0.13, o.cx + 0.13, h.top - 0.05, h.top + 0.26, 0.22)
    for s in (-1, 1):
        F.box(col, o.cx + s * (o.w / 2 + 0.1) - 0.1, o.cx + s * (o.w / 2 + 0.1) + 0.1, o.z1 - 0.3, o.z1, 0.18)


def fence(F, x0, x1, y, h=1.35, col=IRON, gap=0.16, spikes=True, z=0.0):
    """Railings standing on the ground at depth y (negative = before the wall)."""
    if K.FAR:
        return
    for zz in (z + 0.18, z + h - 0.16):
        F.box(col, x0, x1, zz, zz + 0.04, -y + 0.02, y + 0.02, "FKT")
    n = max(2, int(abs(x1 - x0) / gap))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        F.box(col, x - 0.011, x + 0.011, z, z + h - (0.0 if spikes else 0.14), -y + 0.011, y + 0.011, "FKLR")
