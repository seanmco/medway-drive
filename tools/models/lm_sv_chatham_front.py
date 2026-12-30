# Builds every model of scripts/lm_sv_chatham_front.gd: python -I tools/models/lm_sv_chatham_front.py [name ...]
# Footprints are read from the tile, ground levels are the LIDAR heights beside each wall. No photo is used.
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lm_sv_chatham_front_kit import *
import lm_sv_chatham_front_kit as kit

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = json.load(open(ROOT + "/data/tiles/t_-1_0.json", encoding="utf-8"))
BLACK, GOLD, NAVY, WHITE, DARK = "#22242a", "#b39a3a", "#1f2a44", "#e9e8e2", "#2a2c30"
MODELS = {}


def ring(x, z):
    """The mapped outline with this first point (and, where two share it, the first one)."""
    for f in D:
        p = f.get("p") or []
        if "building" in f["t"] and len(p) > 5 and abs(p[0] / 10 - x) < 0.06 and abs(p[1] / 10 - z) < 0.06:
            return [(p[i] / 10, p[i + 1] / 10) for i in range(0, len(p) - 2, 2)]
    raise ValueError((x, z))


def model(fn):
    MODELS[fn.__name__] = fn
    return fn


def edge(r, x, z):
    """The side of r whose middle is nearest to (x, z)."""
    return min(edges(r), key=lambda w: math.hypot(w.a[0] + w.d[0] * w.L / 2 - x, w.a[1] + w.d[1] * w.L / 2 - z))


def spread(L, pitch, margin=1.0):
    n = max(1, int((L - 2 * margin) / pitch + 0.35))
    p = (L - 2 * margin) / n
    return [margin + p * (i + 0.5) for i in range(n)]


def inside(p, r):
    c = False
    for i in range(len(r)):
        a, d = r[i - 1], r[i]
        if (a[1] > p[1]) != (d[1] > p[1]) and p[0] < (d[0] - a[0]) * (p[1] - a[1]) / (d[1] - a[1]) + a[0]:
            c = not c
    return c


def solar(r, y, ang, keep=(), pitch=2.3, inset=1.7, lift=.12):
    """Rows of dark solar panels on a flat roof, tilted a little; keep: (x, z, radius) places left free."""
    q = offset(r, -inset)
    c, s = math.cos(ang), math.sin(ang)
    P = lambda u, v: (u * c - v * s, u * s + v * c)
    us = [p[0] * c + p[1] * s for p in q]
    vs = [-p[0] * s + p[1] * c for p in q]
    ok = lambda u, v: inside(P(u, v), q) and all(math.dist(P(u, v), k[:2]) > k[2] for k in keep)
    v = min(vs) + .4
    while v < max(vs) - 1.2:
        u, run = min(us), None
        while u < max(us) + 1.1:
            good = all(ok(uu, vv) for uu in (u, u + 1.0) for vv in (v, v + 1.1))
            if good and run is None:
                run = u
            if not good and run is not None:
                if u - run > 1.9:
                    a, d, e, f = P(run, v), P(u, v), P(u, v + 1.1), P(run, v + 1.1)
                    A = lambda p, h: (p[0], y + h, p[1])
                    face("#1c2636", [A(a, lift), A(d, lift), A(e, lift + .34), A(f, lift + .34)], UP)
                    if not G.far:
                        face("#8d9194", [A(f, 0), A(e, 0), A(e, lift + .34), A(f, lift + .34)], (-s, 0, c))
                        for k in range(1, int((u - run) / 2.0)):
                            g0, g1 = P(run + 2.0 * k, v), P(run + 2.0 * k, v + 1.1)
                            g2, g3 = P(run + 2.0 * k + .06, v + 1.1), P(run + 2.0 * k + .06, v)
                            face("#59626e", [A(g0, lift + .02), A(g3, lift + .02), A(g2, lift + .36), A(g1, lift + .36)], UP)
                run = None
            u += 1.0
        v += pitch


def cut(r, p, n):
    """The part of the outline r on the side of the line through p that n points to."""
    f = lambda q: (q[0] - p[0]) * n[0] + (q[1] - p[1]) * n[1]
    r, out = orient(r), []
    for i in range(len(r)):
        a, d = r[i - 1], r[i]
        if (f(a) > 0) != (f(d) > 0):
            out.append(mix(a, d, f(a) / (f(a) - f(d))))
        if f(d) > 0:
            out.append(d)
    return out


def roof_flat(r, y, coping, key=K + "felt", h=0.5):
    flat(key, r, y - 0.35)
    parapet(coping, r, y, h=0.22, o=0.06, inn=0.3)
    if not G.far:
        for w in edges(r):                       # inside of the parapet
            face(coping, [w.P(0, y - .4, -.3), w.P(w.L, y - .4, -.3), w.P(w.L, y, -.3), w.P(0, y, -.3)], neg(w.N))


# ---------------------------------------------------------------- waterfront flats
def flats(r, brick, base, floors, gf=4.2, fh=3.0, stacks=(), doors=(), pitch=3.5, wrap=None, white=(), blank=(), top=None, coping="#4a4642", win=(0.95, 1.95), proj=()):
    """stacks: (x, z, share along the side) of a stack of recessed balconies; proj: the same for square ones standing out;
    doors: sides (x, z) with service doors; wrap: test(x, z) for the corner points that carry a curved balcony."""
    y1 = base + gf + floors * fh
    es = edges(r)
    at = lambda lst, w: [s for s in lst if edge(r, s[0], s[1]).a == w.a]
    for w in es:
        dr = []
        if at(doors, w):
            us = spread(w.L, 4.4, 1.2)
            for i, u in enumerate(us):
                dr.append(op(u, 1.9, base + 0.05, base + 2.7, "door", col="#17181b", dep=.12, reveal="#17181b") if i % 3 != 2
                          else op(u, 2.6, base + 0.5, base + 2.9, "win", frame=BLACK, nx=3, nz=1, lit=.6))
        lo = base - 1.3
        wall(w, brick, 0, w.L, lo, base + gf - 0.95, dr)
        rect(w, BLACK, 0, w.L, base + gf - 0.95, base + gf, 0.03)          # black louvre band
        if not G.far:
            for k in range(4):
                bx(w, "#33363d", 0, w.L, base + gf - .84 + k * .21, base + gf - .77 + k * .21, .03, .07, ends=False, bottom=False)
        bal = [(w.L * s[2], 3.2) for s in at(stacks, w)]
        if w.L < 3.0 or at(blank, w):
            us = [] if w.L < 3.0 else spread(w.L, 5.2, 1.6)
        else:
            us = spread(w.L, pitch, 0.9)
        rect(w, brick, 0, 0, 0, 0)
        for f in range(floors):
            y = base + gf + f * fh
            ops = [op(u, bw, y + 0.05, y + 2.55, "balc", dep=1.0, frame="#3a3c40", nx=2, nz=1, reveal=WHITE if at(white, w) else "#6b5a4a", col=GOLD) for u, bw in bal]
            for i, u in enumerate(us):
                u += (0.45 if (f + i) % 2 else -0.45) if pitch > 2.8 else 0
                ww, hh = win if (f + i) % 3 else (win[0], win[1] * .72)      # tall and small in turn
                if at(blank, w) and (f + i) % 2:
                    continue
                if u - ww / 2 < .35 or u + ww / 2 > w.L - .35 or any(abs(u - b) < (bw + ww) / 2 + .3 for b, bw in bal):
                    continue
                ops.append(op(u, ww, y + 2.5 - hh, y + 2.5, fw=0, reveal="#33302e", dep=.16))
            wall(w, brick, 0, w.L, y, y + fh, ops)
            for s in at(white, w):
                bx(w, WHITE, w.L * s[2] - 1.9, w.L * s[2] + 1.9, y - .16, y + .04, 0, .12)
            for s in at(proj, w):                                          # square balconies standing out
                u = w.L * s[2]
                bx(w, "#4a4c50", u - 1.5, u + 1.5, y - .12, y + .02, 0, 1.35)
                for o0, o1, a, b in ((1.3, 1.35, u - 1.5, u + 1.5),):
                    bx(w, K + "gold", a, b, y + .02, y + 1.12, o0, o1)
                for uu, h in ((u - 1.5, neg(w.D)), (u + 1.5, w.D)):
                    face(K + "gold", [w.P(uu, y + .02, 0), w.P(uu, y + .02, 1.35), w.P(uu, y + 1.12, 1.35), w.P(uu, y + 1.12, 0)], h)
    if wrap:
        o, q = orient(r), None
        q = offset(o, 1.15)
        n = len(o)
        for f in range(floors):
            y = base + gf + f * fh
            for i in range(n):
                j = (i + 1) % n
                if not (wrap(*o[i]) and wrap(*o[j])):
                    continue
                w = W(q[i], q[j])
                rect(w, K + "gold", 0, w.L, y, y + 1.12)
                rect(w, WHITE, 0, w.L, y - .2, y)
                back = [(p[0], y + 1.12, p[1]) for p in (q[i], q[j])]
                face(K + "gold", [w.P(0, y, 0), w.P(w.L, y, 0), w.P(w.L, y + 1.12, 0), w.P(0, y + 1.12, 0)], neg(w.N))
                Q = [o[i], o[j], q[j], q[i]]
                face(WHITE, [(p[0], y, p[1]) for p in Q], UP)
                face(WHITE, [(p[0], y - .2, p[1]) for p in Q], neg(UP))
                for k, m in ((i, (i - 1) % n), (j, (j + 1) % n)):          # closed ends
                    if not wrap(*o[m]):
                        h = (o[m][0] - o[k][0], 0, o[m][1] - o[k][1])
                        face(K + "gold", [(o[k][0], y, o[k][1]), (q[k][0], y, q[k][1]), (q[k][0], y + 1.12, q[k][1]), (o[k][0], y + 1.12, o[k][1])], h)
    if top is None:
        for w in es:
            rect(w, brick, 0, w.L, y1, y1 + 0.7)
        roof_flat(r, y1 + 0.7, coping, K + "palefelt")
    return y1


@model
def pioneer():
    r = ring(-479.6, 610.2)
    y = flats(r, K + "buff", 4.4, 7, stacks=[(-452, 626.8, .30), (-452, 626.8, .74), (-460, 606.7, .2), (-460, 606.7, .5), (-460, 606.7, .8), (-437, 618, .5)],
              white=[(-452, 626.8, .74)], doors=[(-452, 626.8)])
    s1 = offset(cut(r, (-456, 614), (-.99, -.12)), -.35)          # the roof steps up towards the wide end
    s2 = offset(cut(r, (-467, 614), (-.99, -.12)), -.7)
    for q, h in ((s1, 1.9), (s2, 3.2)):
        for w in edges(q):
            rect(w, K + "buff", 0, w.L, y + .3, y + h)
        roof_flat(q, y + h, "#4a4642", K + "palefelt")
    solar(cut(r, (-456, 614), (.99, .12)), y + .36, .09, [(-447.5, 617.5, 4.2)])
    solar(cut(s1, (-467, 614), (.99, .12)), y + 1.56, .09, inset=1.0)
    solar(s2, y + 2.86, .09, inset=1.0)
    box("#55585a", -447.5, 617.5, y + .3, 5, 1.5, 4, 0.09)


@model
def sterlet():
    r = ring(-526.5, 623.6)
    y = flats(r, K + "brown", 3.8, 6, doors=[(-510, 628)], pitch=4.0, stacks=[(-526, 614, .5)],
              wrap=lambda x, z: x > -500 or (x > -504 and z < 612))
    q = cut(r, (-510, 618), (-1, 0))                             # the parapet is one step higher on the west half
    for w in edges(q):
        inner = abs(w.n[0]) > .99 and abs(w.a[0] + 510) < .1
        rect(w, K + "brown", 0, w.L, y + .7, y + 1.6, .02)
        face(K + "brown", [w.P(0, y + .3, -.3), w.P(w.L, y + .3, -.3), w.P(w.L, y + 1.6, -.3), w.P(0, y + 1.6, -.3)], neg(w.N))
    parapet("#d2d2cc", q, y + 1.6, h=.2, o=.08, inn=.32)
    solar(r, y + .36, -.06, [(-510, 618, 5.2)])
    box("#55585a", -510, 618, y + .3, 7, 1.7, 5, 0.05)


@model
def ardent():
    r = ring(-498.1, 592.6)
    y = flats(r, K + "buff", 4.2, 6, stacks=[(-477, 596.2, .25), (-477, 596.2, .75), (-468, 580.6, .3), (-468, 580.6, .7)], doors=[(-477, 596.2)])
    solar(r, y + .36, .1, [(-478, 587, 5.8)])
    box("#55585a", -478, 587, y + .3, 8, 1.6, 4.5, 0.1)


def chamfer(r, d):
    """A four-sided outline with its corners cut off, d from each corner."""
    r, out = orient(r), []
    for i in range(len(r)):
        a, c, e = r[i - 1], r[i], r[(i + 1) % len(r)]
        out += [mix(c, a, d / math.dist(a, c)), mix(c, e, d / math.dist(c, e))]
    return [(round(x, 2), round(z, 2)) for x, z in out]


ORION = chamfer(ring(-536.1, 595.7), 4.6)      # aerial note: six to eight sides, corners cut; the map has a plain rectangle


@model
def orion():
    r = ORION
    y = flats(r, K + "greybr", 3.8, 3, gf=3.6, stacks=[(-514, 563, .5), (-535, 568, .2), (-535, 568, .5), (-535, 568, .8), (-522, 583, .3), (-522, 583, .7)], doors=[(-522, 583)])
    q = offset(ORION, -5.2)                                      # raised inner box
    for w in edges(q):
        rect(w, K + "greybr", 0, w.L, y + .3, y + 2.3)
    roof_flat(q, y + 2.3, "#4a4642", K + "palefelt")
    solar(q, y + 1.98, -.722, inset=.8)


@model
def conway():
    r = ring(-569.6, 596.0)
    y = flats(r, K + "conway", 4.0, 6, blank=[(-549, 629), (-563, 593)], pitch=3.8, top="fold",
              proj=[(-549, 608.7, .2), (-549, 608.7, .5), (-549, 608.7, .8)], win=(0.9, 1.5))
    # grey, nearly flat roof with one slight fold, higher along the west long edge (which edge is higher is assumed)
    N, S, SE, NE = (-569.6, 596.0), (-555.7, 631.8), (-542.0, 626.6), (-556.0, 590.8)
    FS, FN = mix(SE, S, .62), mix(NE, N, .62)
    A = lambda p, h: (p[0], y + h, p[1])
    h1, h2, k = 1.35, 1.75, K + "conway"
    w = W(N, S) if W(N, S).n[0] < 0 else W(S, N)
    rect(w, k, 0, w.L, y, y + h2)
    for a, f, d in ((SE, FS, S), (NE, FN, N)):
        out = (.36, 0, .93) if a is SE else (-.36, 0, -.93)
        face(k, [A(a, 0), A(f, 0), A(f, h1)], out)
        face(k, [A(f, 0), A(d, 0), A(d, h2), A(f, h1)], out)
    face(K + "palefelt", [A(SE, 0), A(NE, 0), A(FN, h1), A(FS, h1)], UP)
    face(K + "palefelt", [A(FS, h1), A(FN, h1), A(N, h2), A(S, h2)], UP)
    for a, d, ha, hd in ((SE, NE, 0, 0), (NE, FN, 0, h1), (FN, N, h1, h2), (N, S, h2, h2), (S, FS, h2, h1), (FS, SE, h1, 0)):   # dark metal edge
        w = W(a, d)
        s = 1 if (a[0] + 555.8) * w.n[0] + (a[1] - 611.3) * w.n[1] > 0 else -1
        P = lambda u, h, o: w.P(u, y + h, o * s)
        face("#4a4642", [P(0, ha - .1, .1), P(w.L, hd - .1, .1), P(w.L, hd + .16, .1), P(0, ha + .16, .1)], (w.n[0] * s, 0, w.n[1] * s))
        face("#4a4642", [P(0, ha + .16, .1), P(w.L, hd + .16, .1), P(w.L, hd + .16, -.25), P(0, ha + .16, -.25)], UP)
        face("#4a4642", [P(0, ha - .02, -.25), P(w.L, hd - .02, -.25), P(w.L, hd + .16, -.25), P(0, ha + .16, -.25)], (-w.n[0] * s, 0, -w.n[1] * s))
    ax = (NE[0] - SE[0], NE[1] - SE[1])                          # solar rows along the roof, lying on the two slopes
    for t, t1 in ((.10, .19), (.26, .35), (.42, .51), (.68, .77), (.85, .94)):
        hh = lambda t: h1 * t / .62 if t < .62 else h1 + (h2 - h1) * (t - .62) / .38
        for u0, u1 in ((.05, .30), (.34, .62), (.66, .95)):
            q = [(mix(mix(SE, S, tt), mix(NE, N, tt), u), hh(tt) + .16) for u, tt in ((u0, t), (u1, t), (u1, t1), (u0, t1))]
            face("#1c2636", [A(p, h) for p, h in q], UP)


# ---------------------------------------------------------------- variety store and warehouse
@model
def store():
    r = ring(-575.0, 592.5)
    b, t = 4.4, 11.9
    for w in edges(r):
        s = w.n[1] > .8                 # Medway Street side
        west = w.n[0] < -.8
        ops = []
        if s or w.n[0] > .8:
            us = spread(w.L, 9.0, 0.4)
            for i, u in enumerate(us):
                if s and i in (1, 3):   # a blue door at the foot of the glazing
                    ops += [op(u, 1.3, b, b + 2.3, "door", col="#2a4fa0", reveal="#2a4fa0", nx=1), op(u, 1.3, b + 2.45, b + 4.7, frame="#2a4fa0", nx=1, nz=2, lit=.7)]
                else:
                    ops.append(op(u, 1.3, b + .3, b + 4.7, frame="#2a4fa0", nx=1, nz=4, lit=.7))
        elif west:
            ops = [op(w.L / 2, 9.0, b + .02, b + 3.6, "shop", frame="#2a4fa0", nx=6, nz=2, col="#2a4fa0", riser=.12)]
        wall(w, K + "shed", 0, w.L, b - 1.3, b + 5.0, ops)
        rect(w, K + "rib", 0, w.L, b + 5.0, t, .06, (.93, .93, .91))
        for y in (b + 5.0, t - .22):
            bx(w, "#2a4fa0", 0, w.L, y, y + .2, 0, .14, ends=False)
        if west or s:
            sign("ROPEWALK STORES", w, w.L * .5, b + 6.3, .16, .95, "#2a4fa0", 11)
    roof_flat(r, t, "#d9dadb")


@model
def warehouse():
    r = ring(-505.9, 695.1)
    b, t = 4.9, 14.6
    ware, buff = K + "ware", K + "warebuff"
    find = lambda x, z: min(range(len(r)), key=lambda i: math.dist(r[i], (x, z)))
    a0, a1, b0, b1 = find(-489.1, 667.4), find(-486.1, 701.0), find(-473.9, 660.6), find(-471.9, 693.8)
    tw, te = 13.2, 10.8                       # west buff-brown block, middle block, low east block
    blocks = [(r[a1:] + r[:a0 + 1], tw), (r[a0:b0 + 1] + r[b1:a1 + 1], t), (r[b0:b1 + 1], te)]
    joints = {frozenset((r[a0], r[a1])): tw, frozenset((r[b0], r[b1])): te}
    for q, top in blocks:
        for w in edges(q):
            low = joints.get(frozenset((w.a, w.b)))
            if low is not None:               # the step between two blocks shows above the lower roof only
                rect(w, ware, 0, w.L, low - .5, top)
                continue
            mx, mz = w.a[0] + w.d[0] * w.L / 2, w.a[1] + w.d[1] * w.L / 2
            key = buff if top == tw else ware
            ops = []
            if w.n[1] < -.6 and w.L > 7 and mx > -472:
                ops = [op(w.L - 2.6, 3.6, b, b + 3.6, "roller", col="#9a9da0", reveal="#6b6e70")]
            if w.L > 7:                       # upper windows in small groups of three
                for y in ([top - 3.0, top - 6.0] if top == t else [top - 3.1] if top == tw else []):
                    for g in spread(w.L, 9.5, 1.0):
                        for k in (-1.25, 0, 1.25):
                            if .7 < g + k < w.L - .7:
                                ops.append(op(g + k, .95, y, y + 1.5, frame=WHITE, nx=1, nz=2))
            wall(w, key, 0, w.L, b - 1.6, top, ops)
        roof_flat(q, top, "#8f8a82")
    # plain dark blue stair tower, glazed stair beside it, on the projecting north block
    a = 0.327
    box("#454f61", -481.6, 661.9, t - 8.4, 6.0, 11.4, 5.6, -a)
    w = edge(r, -480, 658.6)
    bx(w, "#454f61", w.L - 6.3, w.L - .1, b - 1.2, t + 3.0, 0, .12)
    bx(w, "#5a5d60", w.L - 9.6, w.L - 6.3, b, t, 0, .10)
    for k in range(4):
        rect(w, K + "glass", w.L - 9.4, w.L - 6.5, b + .3 + k * 2.05, b + 2.15 + k * 2.05, .13, lit(.7))
    w = edge(r, -469, 659.5)
    bx(w, "#8d9194", .1, w.L - .1, b - .6, b + 5.2, 0, .1)
    rect(w, "#a9acae", .8, w.L - .8, b, b + 4.0, .14)
    box("#777a7c", -480, 682, t - .35, 9, 2.2, 7, .3)
    box("#8f9294", -495, 680, tw - .35, 5, 1.6, 4, 0)


# ---------------------------------------------------------------- Mountbatten House
AX = (-0.517, 0.856)            # along the slab, south-west
def mb(s, v, o=(-360.4, 636.8)):
    return (o[0] + AX[0] * s + AX[1] * v, o[1] + AX[1] * s - AX[0] * v)


@model
def mountbatten():
    con, br = K + "conc", K + "tower"
    y0, yt, rows = 17.2, 48.6, 10
    rh = (yt - y0) / rows
    c = [mb(.7, .9), mb(68.0, .9), mb(68.0, 14.7), mb(.7, 14.7)]
    accents = ("#e39a2c", "#2f6fc0", "#c23a35")
    for w in edges(c):
        if w.L < 20:
            if w.n[1] > 0:                                      # plain brick end wall with one dark slot
                wall(w, br, 0, w.L, 15.0, yt + .6, [op(w.L * .5, 1.0, y0 + 1.0, yt - 1.2, "blank", col="#1b1c20", reveal="#5a2c22", dep=.35)])
            continue
        n = 22
        p = (w.L - 1.0) / n
        rect(w, con, 0, w.L, 4.0 if w.n[0] > 0 else 15.0, y0, .0)
        for i in range(rows):
            y = y0 + i * rh
            bx(w, con, 0, w.L, y, y + 1.0, -.25, .05, ends=False)
            if G.far:
                rect(w, "#6f8296", .5, w.L - .5, y + 1.0, y + rh, -.2)
            for k in range(n):
                u0, u1 = .5 + p * k + .18, .5 + p * (k + 1) - .18
                acc = int(rnd() * 8) == 0
                col = accents[int(rnd() * 2.99)]
                if G.far:
                    if acc:
                        rect(w, col, u0, u1, y + .9, y + rh - .1, .02)
                    elif k % 2 == 0:
                        rect(w, K + "glassblue", u0, u1, y + 1.05, y + rh - .08, -.1, lit())
                    continue
                rect(w, K + "glassblue", u0, u1, y + 1.0, y + rh, -.22, lit())
                f = "#8593a3"
                um = u0 + (u1 - u0) * .62
                rect(w, f, um - .05, um + .05, y + 1.0, y + rh, -.18)
                if acc:
                    for a, b, d, e in ((u0, u0 + .2, y + .92, y + rh), (u1 - .2, u1, y + .92, y + rh), (u0, u1, y + .92, y + 1.12), (u0, u1, y + rh - .2, y + rh)):
                        rect(w, col, a, b, d, e, .10)
                    if int(rnd() * 5) == 0 and i > 0:          # a small coloured balcony
                        bx(w, col, u0 - .1, u1 + .1, y + .78, y + 1.95, .05, 1.0)
        if not G.far:
            for k in range(n + 1):
                u = .5 + p * k
                bx(w, con, u - .18, u + .18, y0, yt, -.25, .05, top=False, bottom=False)
        rect(w, con, 0, .5, y0, yt); rect(w, con, w.L - .5, w.L, y0, yt)
        rect(w, con, 0, w.L, yt, yt + .6, .05)
    flat(K + "felt", c, yt + .3)
    parapet(con, c, yt + .6, h=.3, o=.1)
    q = [mb(12, 5), mb(40, 5), mb(40, 11), mb(12, 11)]
    prism("#8d8a84", q, yt + .3, yt + 3.0, K + "felt")
    # brick lift tower, north-east end
    T = [(-360.4, 636.8), (-359.7, 634.9), (-356.6, 634.1), (-338.4, 636.0), (-344.8, 646.8), (-347.7, 645.3), mb(.75, 15.3), mb(.75, 0)]
    T = offset([T[0], T[1], T[2], T[3], T[4], T[5], T[7]], .42)
    for w in edges(T):
        rect(w, br, 0, w.L, 2.6, 54.0)
    flat(K + "felt", T, 53.7)
    parapet(K + "sill", T, 54.0, h=.5, o=.12)
    box(br, -350.5, 640.0, 53.7, 9, 2.2, 6, .1)


def podium_solid():
    """What stops a walker at the Pentagon's west front: piers, wall between them, porch and entrance block."""
    A, B, Dd, E = (-360.4, 636.8), (-372.8, 657.7), (-376.2, 663.7), (-396.7, 696.9)
    F0, F1 = (-375.2, 656.2), (-378.8, 662.0)
    def front(a, b):
        w = W(a, b)
        s = 1 if w.n[0] < 0 else -1
        n = max(2, round(w.L / 4.6))
        out = []
        for k in range(n + 1):
            u = w.L / n * k
            lo, hi = max(0, u - .75), min(w.L, u + .75)
            for uu, o in ((lo, .45), (max(lo, u - .4), 1.1), (min(hi, u + .4), 1.1), (hi, .45)):
                out.append(w.P(uu, 0, o * s))
        return out
    w = W(F0, F1)
    s = 1 if w.n[0] < 0 else -1
    q = front(A, B) + [w.P(-.45, 0, .45 * s), w.P(0, 0, .45 * s), w.P(0, 0, 1.07 * s), w.P(w.L, 0, 1.07 * s), w.P(w.L, 0, .45 * s), w.P(w.L + .45, 0, .45 * s)] + front(Dd, E)
    w = W(E, (-395.3, 698.3))
    s = 1 if w.n[1] > 0 else -1
    q += [w.P(-.3, 0, .45 * s), w.P(w.L, 0, .45 * s)]
    q = [(p[0], p[2]) for p in q] + [(-393.0, 696.0), (-372.0, 663.0), (-369.6, 657.5), (-358.6, 639.0)]
    return [p for i, p in enumerate(q) if math.dist(p, q[i - 1]) > .02]


@model
def podium():
    """West side of the Pentagon under the slab: brick piers standing forward, wedge sills, shop windows, entrance porch."""
    br, si = K + "tower", K + "sill"
    A, B, Dd, E = (-360.4, 636.8), (-372.8, 657.7), (-376.2, 663.7), (-396.7, 696.9)
    fas = ["#1f2a44", "#2a2c30", "#26324f", "#33302e"]
    names = ["SHOES", "", "BAKERY", "", "CARDS & GIFTS", "", "OPTICIAN", "", "", "TRAVEL", "", "", ""]
    ni = 0
    for a, b in ((A, B), (B, Dd), (Dd, E)):
        if a is B:
            continue
        w = W(a, b)
        if w.n[0] > 0:
            w = W(b, a)
        o = .45
        n = max(2, round(w.L / 4.6))
        p = w.L / n
        ops, shops = [], []
        for k in range(n):
            u = p * (k + .5)
            ops += [op(u - .75, .95, 9.7, 12.0, fw=.06, nx=1, frame=DARK, dep=.3, reveal="#7a3626"), op(u + .75, .95, 9.7, 12.0, fw=.06, nx=1, frame=DARK, dep=.3, reveal="#7a3626"),
                    op(u - .75, .95, 13.5, 15.8, fw=.06, nx=1, frame=DARK, dep=.3, reveal="#7a3626"), op(u + .75, .95, 13.5, 15.8, fw=.06, nx=1, frame=DARK, dep=.3, reveal="#7a3626")]
            shops.append(op(u, p - 1.5, 4.3, 7.3, "shop", nx=3, nz=1, frame="#d9d8d2", col="#4a4c50"))
        wall(w, br, 0, w.L, 8.5, 17.3, ops, o)
        wall(w, "#cfcdc6", 0, w.L, 3.2, 7.4, shops, o)
        for k in range(n):
            c = fas[k % 4]
            bx(w, c, p * k + .7, p * (k + 1) - .7, 7.4, 8.5, o, o + .12, ends=False)
            if names[ni % len(names)]:
                sign(names[ni % len(names)], w, p * (k + .5), 7.95, o + .15, .42, "#f0eee6", p - 2.2)
            ni += 1
            u = p * (k + .5)
            for y in (9.7, 13.5):                              # big wedge sill, thin head
                q = [w.P(u - p / 2 + .7, y, o), w.P(u + p / 2 - .7, y, o), w.P(u + p / 2 - .7, y - .55, o + .5), w.P(u - p / 2 + .7, y - .55, o + .5)]
                face(si, q, (w.N[0], 1.0, w.N[2]))
                bx(w, si, u - p / 2 + .7, u + p / 2 - .7, y - .95, y - .55, o, o + .5, ends=False, top=False)
                bx(w, si, u - 1.4, u + 1.4, y + 2.3, y + 2.6, o, o + .1, ends=False)
        for k in range(n + 1):                                  # piers with chamfered sides
            u = p * k
            lo, hi = max(0, u - .75), min(w.L, u + .75)
            for y1, y2, key in ((3.2, 17.0, br),):
                pts = [(lo, o), (max(lo, u - .4), o + .65), (min(hi, u + .4), o + .65), (hi, o)]
                for (ua, oa), (ub, ob) in zip(pts, pts[1:]):
                    if math.hypot(ub - ua, ob - oa) > .05:
                        nu, no = -(ob - oa), (ub - ua)
                        face(key, [w.P(ua, y1, oa), w.P(ub, y1, ob), w.P(ub, y2, ob), w.P(ua, y2, oa)], (w.d[0] * nu + w.n[0] * no, 0, w.d[1] * nu + w.n[1] * no))
                face(si, [w.P(u_, 17.0, o_) for u_, o_ in pts], UP)
        bx(w, si, 0, w.L, 17.0, 17.45, -.4, o + .12)
        rect(w, br, 0, w.L, 17.0, 17.4, o)
        face(K + "felt", [w.P(0, 17.3, o), w.P(w.L, 17.3, o), w.P(w.L, 17.3, -1.6), w.P(0, 17.3, -1.6)], UP)
    # south end, round to the low shops
    for a, b in (((-396.7, 696.9), (-395.3, 698.3)), ((-395.3, 698.3), (-384.7, 708.2))):
        w = W(a, b)
        c = (-388, 698)
        if (c[0] - a[0]) * w.n[0] + (c[1] - a[1]) * w.n[1] > 0:
            w = W(b, a)
        rect(w, br, -.4, w.L + .4, 3.2, 17.3, .45)
    # white steel gabled glass porch
    F0, F1 = (-375.2, 656.2), (-378.8, 662.0)          # the entrance block stands forward of the piers
    for a, b in ((B, F0), (F1, Dd)):
        w = W(a, b)
        if (-370 - a[0]) * w.n[0] + (662 - a[1]) * w.n[1] > 0:
            w = W(b, a)
        rect(w, br, -.45, w.L + .45, 3.2, 17.3, .45)
        bx(w, si, -.5, w.L + .5, 17.0, 17.45, -.4, .57)
    w = W(F1, F0) if W(F1, F0).n[0] < 0 else W(F0, F1)
    wh = "#eef0ef"
    bx(w, br, -.45, w.L + .45, 3.2, 17.3, 0, .45)
    bx(w, si, -.5, w.L + .5, 17.0, 17.45, -.4, .57)
    bx(w, "#f1f0ea", w.L / 2 - 2.6, w.L / 2 + 2.6, 10.9, 12.3, .45, .62)
    sign("PENTAGON", w, w.L / 2, 11.6, .66, .85, "#7e3426", 4.6)
    L, dp, ye, ya = w.L, 1.05, 7.2, 8.9     # shallow: the walkers' street passes close by
    for i in range(4):
        u = .1 + (L - .2) * i / 3
        bx(w, wh, u - .08, u + .08, 4.0, ye if i in (0, 3) else ye + .95, dp - .16, dp)
    for u, h in ((.1, neg(w.D)), (L - .1, w.D)):
        face(K + "shop", [w.P(u, 4.2, .45), w.P(u, 4.2, dp - .1), w.P(u, ye, dp - .1), w.P(u, ye, .45)], h, (.5, .46, .38))
        for y in (4.2, 5.7, 7.1):
            face(wh, [w.P(u + (.02 if h == w.D else -.02), y, .45), w.P(u + (.02 if h == w.D else -.02), y, dp), w.P(u + (.02 if h == w.D else -.02), y + .1, dp), w.P(u + (.02 if h == w.D else -.02), y + .1, .45)], h)
    rect(w, K + "shop", .2, L - .2, 4.1, 7.0, .5, (.62, .55, .45))
    bx(w, wh, 0, L, ye - .12, ye + .06, dp - .2, dp + .02)
    face(K + "shop", [w.P(.1, ye, dp - .06), w.P(L - .1, ye, dp - .06), w.P(L / 2, ya, dp - .06)], w.N, (.5, .46, .38))
    for a, b in ((0, L / 2), (L, L / 2)):
        s = 1 if b > a else -1
        nrm = (-w.d[0] * s, 1.6, -w.d[1] * s)
        face("#c9d6da", [w.P(a, ye, .4), w.P(a, ye, dp + .15), w.P(b, ya, dp + .15), w.P(b, ya, .4)], nrm)
        face(wh, [w.P(a, ye, dp + .04), w.P(a, ye + .18, dp + .04), w.P(b, ya + .18, dp + .04), w.P(b, ya, dp + .04)], w.N)
        face("#dfe6e8", [w.P(a, ye - .02, .4), w.P(a, ye - .02, dp + .15), w.P(b, ya - .02, dp + .15), w.P(b, ya - .02, .4)], neg(nrm))


# ---------------------------------------------------------------- Military Road, west side
def shopfront(w, u0, u1, b, h, col, name="", glasscol=None, nx=3, brackets=None, text="#f0eee6", door=True):
    """Shop window with stall riser, posts and fascia, standing on the wall w between u0 and u1."""
    g = u1 - u0
    ops = [op((u0 + u1) / 2, g - .7, b + .02, b + h - .75, "shop", frame=col, nx=nx, nz=1, col=col, riser=.5, fw=.09)]
    wall(w, col, u0, u1, b - 1.0, b + h - .7, ops, .0)
    bx(w, col, u0, u1, b + h - .7, b + h, 0, .22)
    if name:
        sign(name, w, (u0 + u1) / 2, b + h - .35, .25, .34, text, g - 1.0)
    if brackets and not G.far:
        for u in (u0 + .15, u1 - .15):
            bx(w, brackets, u - .15, u + .15, b + h - .95, b + h + .1, 0, .3)


PARADE = [  # first point, wall key, window frame, shop colour, name, stone bands, panes, seen?
    ((-408.9, 672.5), "low", "#e9e8e2", "#2f3a35", "FLORIST", False), ((-411.6, 677.8), "dkred", "#e9e8e2", "#26324f", "", False),
    ((-414.5, 683.7), "ware", "#e9e8e2", "#7a2f2a", "NEWS", False), ((-419.2, 693.1), "orange", "#e9e8e2", "#33302e", "", False),
    ((-421.5, 697.9), "creambr", "#e9e8e2", "#43706f", "HAIR & BEAUTY", True), ((-424.2, 703.3), "dkred", "#f0efe9", "#1c1d20", "PHONES", False),
    ((-426.3, 707.3), "orange", "#5a4636", "#2a2320", "TAILOR", True), ((-428.2, 710.5), "ware", "#e9e8e2", "#26324f", "", False)]


@model
def parade_w():
    b, e0, rt = 4.6, 15.4, 18.4
    for (p0, key, fr, sc, nm, stone) in PARADE:
        r, k = ring(*p0), K + key
        es = edges(r)
        fronts = [w for w in es if w.L > 1.5]
        fw = max(fronts, key=lambda w: w.n[0] + .3 * w.n[1])
        bw = min(fronts, key=lambda w: w.n[0] + .3 * w.n[1])
        e = e0 + (hash_(p0) - .5) * .5
        for w in es:
            if w.a == fw.a:
                shopfront(w, 0, w.L, b, 3.9, sc, nm)
                ops = []
                for u in (w.L * .28, w.L * .72):
                    ops += [op(u, 1.15, b + 4.8, b + 6.9, frame=fr, nx=1, sill=K + "cream" if stone else None), op(u, 1.15, b + 8.0, b + 9.8, frame=fr, nx=1, sill=K + "cream" if stone else None)]
                wall(w, k, 0, w.L, b + 3.9, e, ops)
                bx(w, K + "cream" if stone else k, 0, w.L, e - .3, e, 0, .18, ends=False)
                if stone and key == "orange":
                    for y in (b + 4.4, b + 7.4, b + 10.1):
                        bx(w, K + "cream", 0, w.L, y, y + .18, 0, .06, ends=False)
            elif w.a == bw.a:           # rear, towards Globe Lane
                wall(w, k, 0, w.L, b - 1.3, e, [op(w.L * .5, 1.0, b, b + 2.2, "door", col="#3a3d40", reveal="#3a3d40", nx=1)] if w.L < 5 else
                     [op(w.L * .3, 1.0, b, b + 2.2, "door", col="#3a3d40", reveal="#3a3d40", nx=1), op(w.L * .7, 1.0, b + 4.6, b + 6.2, frame=fr, nx=1), ])
            else:
                rect(w, k, 0, w.L, b - 1.3, e)
        q = [fw.P(0, 0), fw.P(fw.L, 0), bw.P(0, 0), bw.P(bw.L, 0)]
        q = [(p[0], p[2]) for p in q]
        quad_roof(K + "slate", q, e, rt - e, over=.05, gable=k)
        c = mix(q[0], q[3], .5)
        box(k, c[0], c[1], rt - 1.2, .9, 2.0, .6, .48)


def hash_(p):
    v = math.sin(p[0] * 12.9898 + p[1] * 78.233) * 43758.5453
    return v - math.floor(v)


@model
def corner():
    """Pink ornate corner building, Military Road / Globe Lane."""
    r = ring(-417.2, 668.3)
    pk, st = K + "pink", K + "cream"
    b, t = 4.4, 15.6
    C = (-393.2, 665.0)
    nf, ef = edge(r, -402, 660.6), edge(r, -396.3, 671.1)
    cut = 2.4
    for w in edges(r):
        if w.a in (nf.a, ef.a):
            isn = w.a == nf.a
            u0, u1 = (cut, w.L) if isn else (0, w.L - cut)
            n = 4 if isn else 3
            ops = []
            for q in spread(u1 - u0, (u1 - u0 - 1) / n, .5):
                u = u0 + q
                ops += [op(u, 1.7, b + .5, b + 3.3, frame=DARK, nx=2, nz=1, lit=.6), op(u, 1.2, b + 4.8, b + 7.0, frame=WHITE, sill=st), op(u, 1.2, b + 8.0, b + 9.8, frame=WHITE, sill=st)]
            wall(w, pk, u0, u1, b - 1.2, t - .8, ops)
            for y, h, o in ((b + 3.7, .45, .16), (b + 7.45, .2, .08), (t - .8, .4, .3)):
                bx(w, st, u0, u1, y, y + h, 0, o, ends=False)
            rect(w, pk, u0, u1, t - .5, t)
            bx(w, st, u0, u1, t - .02, t + .16, -.3, .06, ends=False)
            if not G.far:                        # balustrade panels on the parapet
                for q in spread(u1 - u0, .55, .4):
                    rect(w, st, u0 + q - .1, u0 + q + .1, t - .35, t - .05, .04)
        else:
            k = K + "ware"
            wall(w, k, 0, w.L, b - 1.3, t, [op(u, 1.0, b + y, b + y + 1.6, frame=WHITE) for u in spread(w.L, 3.6) for y in (4.8, 8.0)] if w.L > 6 else [])
    # curved corner bay
    n0, e0 = nf.P(cut, 0), ef.P(ef.L - cut, 0)
    p0, p1 = (n0[0], n0[2]), (e0[0], e0[2])
    m = mix(p0, p1, .5)
    out = (C[0] - m[0], C[1] - m[1])
    N = 4 if G.far else 7
    arc = []
    DOOR = (1, 2) if G.far else (2, 3, 4)
    for i in range(N + 1):                       # quadratic curve bulging past the mapped corner by nothing
        s = i / N
        arc.append(((1 - s) ** 2 * p0[0] + 2 * s * (1 - s) * C[0] + s * s * p1[0], (1 - s) ** 2 * p0[1] + 2 * s * (1 - s) * C[1] + s * s * p1[1]))
    cen = (m[0] - out[0], m[1] - out[1])
    for i in range(N):
        w = W(arc[i], arc[i + 1])
        if (w.a[0] - cen[0]) * w.n[0] + (w.a[1] - cen[1]) * w.n[1] < 0:
            w = W(arc[i + 1], arc[i])
        door = i in DOOR
        up = [op(w.L / 2, w.L - .1, b + 4.7, b + 7.1, frame=WHITE, nx=1), op(w.L / 2, w.L - .1, b + 8.0, b + 9.9, frame=WHITE, nx=1)] if i % 2 == (N // 2) % 2 else []
        wall(w, pk, 0, w.L, b + 3.2 if door else b - 1.2, t + .3, up)
        if door:
            rect(w, st, 0, w.L, b - 1.2, b + .02)
        elif i in (0, N - 1) and not G.far:      # paired columns beside the entrance, on one plinth
            bx(w, st, .02, w.L - .02, b - .6, b + .5, 0, .42)
            for u in (w.L * .3, w.L * .7):
                q = w.P(u, 0, .24)
                tube(st, (q[0], b + .5, q[2]), (q[0], b + 3.7, q[2]), .14, .12, n=8)
        for y, h, o in ((b + 3.7, .45, .2), (t - .8, .4, .35), (t + .3, .25, .15)):
            bx(w, st, -.05, w.L + .05, y, y + h, 0, o, ends=False)
        if i % 2 != (N // 2) % 2:                # paired columns
            for u in (w.L * .3, w.L * .7):
                q = w.P(u, 0, .2)
                for ya, yb in ((b + 4.2, b + 7.4), (b + 7.7, t - .8)):
                    tube(st, (q[0], ya, q[2]), (q[0], yb, q[2]), .13, .11, n=6)
        # balcony with iron rail over the door
        if abs(i - N // 2) <= 1:
            bx(w, st, -.05, w.L + .05, b + 4.1, b + 4.3, 0, 1.0)
            for y in (b + 4.6, b + 4.9, b + 5.2):
                bx(w, DARK, -.03, w.L + .03, y, y + .05, .93, .98)
            for u in (.02, w.L * .5, w.L - .02):
                bx(w, DARK, u - .02, u + .02, b + 4.3, b + 5.25, .93, .97)
    # the entrance under the balcony: recessed double doors, stone jambs, and a canopy on two brackets
    a, d = arc[DOOR[0]], arc[DOOR[-1] + 1]
    w = W(a, d)
    if (C[0] - m[0]) * w.n[0] + (C[1] - m[1]) * w.n[1] < 0:
        w = W(d, a)
    L, i0 = w.L, -.45
    rect(w, st, 0, L, b - .3, b + 3.2, i0)
    face("#b9b6ae", [(p[0], b + .02, p[1]) for p in [arc[k] for k in range(DOOR[0], DOOR[-1] + 2)]] + [w.P(L if w.a == a else 0, b + .02, i0), w.P(0 if w.a == a else L, b + .02, i0)], UP)
    face(st, [(p[0], b + 3.2, p[1]) for p in [arc[k] for k in range(DOOR[0], DOOR[-1] + 2)]] + [w.P(L if w.a == a else 0, b + 3.2, i0), w.P(0 if w.a == a else L, b + 3.2, i0)], neg(UP))
    for u, h in ((0, w.D), (L, neg(w.D))):
        face(st, [w.P(u, b - .3, 0), w.P(u, b + 3.2, 0), w.P(u, b + 3.2, i0), w.P(u, b - .3, i0)], h)
    rect(w, "#2a2320", .12, L - .12, b + .02, b + 3.05, i0 + .03)
    if not G.far:
        rect(w, K + "glass", .2, L - .2, b + 2.5, b + 2.97, i0 + .05, lit(1))
        for u0, u1 in ((.2, L / 2 - .04), (L / 2 + .04, L - .2)):
            rect(w, "#4a3a30", u0, u1, b + .06, b + 2.4, i0 + .05)
            rect(w, K + "glass", u0 + .12, u1 - .12, b + 1.05, b + 2.28, i0 + .07, lit(1))
        for u in (.0, L):
            bx(w, st, u - .1, u + .1, b + 2.75, b + 3.3, 0, .75)
    q = [w.P(-.35, 0, 0), w.P(L + .35, 0, 0), w.P(L + .3, 0, 1.0), w.P(L * .5, 0, 1.25), w.P(-.3, 0, 1.0)]
    prism(st, [(p[0], p[2]) for p in q], b + 3.3, b + 3.58, bottom=True)
    # shaped parapet over the corner
    w = W(arc[0], arc[-1])
    if (C[0] - m[0]) * w.n[0] + (C[1] - m[1]) * w.n[1] < 0:
        w = W(arc[-1], arc[0])
    L = w.L
    pts = [(L * .18, t + .3), (L * .82, t + .3), (L * .82, t + 1.0), (L * .68, t + 1.2), (L * .6, t + 1.9), (L * .5, t + 2.15), (L * .4, t + 1.9), (L * .32, t + 1.2), (L * .18, t + 1.0)]
    for o, h in ((1.0, w.N), (.65, neg(w.N))):
        face(st, [w.P(u, y, o) for u, y in pts], h)
    for (ua, ya), (ub, yb) in zip(pts[1:], pts[2:] + pts[:1]):
        face(st, [w.P(ua, ya, .65), w.P(ub, yb, .65), w.P(ub, yb, 1.0), w.P(ua, ya, 1.0)], (w.d[0] * (yb - ya), -(ub - ua), w.d[1] * (yb - ya)))
    rr = [p for p in orient(r) if math.dist(p, C) > .3]
    i = min(range(len(rr)), key=lambda i: math.dist(mix(rr[i], rr[(i + 1) % len(rr)], .5), C))
    flat(K + "felt", orient(r), t - .5)


@model
def stone_corner():
    """West corner of Military Road and the High Street: long classical stone front, open corner on two granite columns."""
    r = ring(-449.0, 730.4)
    st = K + "stone"
    b, t = 4.8, 16.6
    ef, sf = edge(r, -426.4, 726.8), edge(r, -442.3, 734.3)
    for w in edges(r):
        lng = w.a in (ef.a, sf.a)
        if not lng:
            k = st if w.L < 4 else K + "ware"
            if w.L < 4:                         # the cut-off corner: stone and fascia carry on over the two columns
                rect(w, st, 0, w.L, b + 3.4, b + 4.6)
                bx(w, "#2a416b", 0, w.L, b + 3.5, b + 4.4, 0, .18, ends=False)
                bx(w, st, 0, w.L, b + 4.4, b + 4.65, 0, .24, ends=False)
                bx(w, st, 0, w.L, t - 1.1, t - .55, 0, .34, ends=False)
            wall(w, k, 0, w.L, b + 4.4 if w.L < 4 else b - 1.3, t, [op(u, 1.1, b + y, b + y + 1.7, frame=WHITE) for u in spread(w.L, 4.0) for y in (5.6, 8.9)] if w.L > 7 else [])
            continue
        n = 6 if w.a == ef.a else 4
        rev = w.a == ef.a
        p = w.L / n
        ops, sh = [], []
        for k in range(n):
            u = p * (k + .5)
            north = rev and (w.P(u, 0)[2] < 722)
            fr = "#7a2f2a" if north else "#6a6d70"
            ops += [op(u, p - 1.5, b + 5.2, b + 8.0, frame=fr, nx=3, nz=2, dep=.25), op(u, p - 1.5, b + 8.8, b + 11.0, frame=fr, nx=3, nz=2, dep=.25)]
            # the corner bay is open at street level
            if math.hypot(w.P(u, 0)[0] + 434.4, w.P(u, 0)[2] - 738.1) < p * .75:
                sh.append(op(u, p - .5, b, b + 3.4, "open", col="#2b2a28", dep=.4, reveal=st))
            else:
                sh.append(op(u, p - .5, b + .02, b + 3.4, "shop", frame="#8a8d90", nx=2, nz=1, col="#5a564e", riser=.4))
        wall(w, st, 0, w.L, b - 1.2, b + 3.5, sh)
        bx(w, "#2a416b", 0, w.L, b + 3.5, b + 4.4, 0, .18, ends=False)
        wall(w, st, 0, w.L, b + 4.4, t, ops)
        for k in range(n + 1):                     # paired pilasters
            for du in (-.42, .42):
                u = min(max(p * k + du, .25), w.L - .25)
                bx(w, st, u - .22, u + .22, b + 4.6, t - 1.1, 0, .16)
        bx(w, st, 0, w.L, t - 1.1, t - .55, 0, .34, ends=False)
        bx(w, st, 0, w.L, b + 4.4, b + 4.65, 0, .24, ends=False)
        sign("BANK CHAMBERS" if not rev else "HOMEWARES", w, w.L * .5, b + 3.95, .21, .5, "#f0eee6", 8)
    # the open corner behind the columns: floor, ceiling and two shop walls set back
    c1, c2 = (-435.7, 738.2), (-433.2, 738.1)
    pe, ps = mix(c2, (-419.6, 715.5), 1 / 6), mix(c1, (-449.0, 730.4), 1 / 4)
    pi = (pe[0] + ps[0] - (c1[0] + c2[0]) / 2, pe[1] + ps[1] - (c1[1] + c2[1]) / 2)
    flat("#d8d5cc", [c1, c2, pe, pi, ps], b + 3.42, False)
    flat("#9a978f", [c1, c2, pe, pi, ps], b + .36)
    for a, d in ((pe, pi), (pi, ps)):
        w = W(a, d)
        if (c1[0] - a[0]) * w.n[0] + (c1[1] - a[1]) * w.n[1] < 0:
            w = W(d, a)
        wall(w, st, 0, w.L, b - .8, b + 3.45, [op(w.L / 2, w.L - .6, b + .4, b + 3.1, "shop", frame="#8a8d90", nx=2, nz=1, col="#5a564e", riser=.3)])
    for x, z in ((-435.2, 737.6), (-433.6, 737.4)):
        tube("#8a6f66", (x, b - .6, z), (x, b + 3.5, z), .26, .24, n=8)
    roof_flat(r, t, st)


# ---------------------------------------------------------------- Military Road, east side
@model
def cream_shop():
    r = ring(-395.3, 698.3)
    b, t = 4.6, 11.6
    fr = edge(r, -398.3, 704.3)
    for w in edges(r):
        if w.a == fr.a:
            shopfront(w, 0, w.L, b, 3.5, "#2f5a3c", "ESTATE AGENTS", nx=3)
            if not G.far:
                for k in range(4):
                    u = .2 + (w.L - .4) * k / 3
                    bx(w, NAVY, u - .14, u + .14, b - .5, b + 2.8, 0, .1)
                for k in range(3):
                    bx(w, K + "low", .5 + (w.L - .4) * k / 3, (w.L - .4) * (k + 1) / 3 - .1, b - .5, b + .5, 0, .07)
            wall(w, K + "creamr", 0, w.L, b + 3.5, t, [op(u, 1.3, b + 4.4, b + 6.0, frame=WHITE, nx=3, nz=3, sill="#e9e8e2", fw=.05) for u in spread(w.L, 4.2, .8)])
            u = w.L * .335                             # small round red mark between the windows
            face("#a03a30", [w.P(u + .28 * math.cos(a * math.tau / 10), b + 5.3 + .28 * math.sin(a * math.tau / 10), .05) for a in range(10)], w.N)
        else:
            rect(w, K + "creamr", 0, w.L, b - 1.2, t)
    roof_flat(r, t, "#d8cfb0")


@model
def brown_shop():
    r = ring(-401.3, 710.3)
    b, t = 4.8, 11.3
    fr = edge(r, -403.2, 714)
    for w in edges(r):
        if w.a == fr.a:
            shopfront(w, 0, w.L, b, 3.5, NAVY, "LETTINGS", nx=3)
            wall(w, K + "yellow", 0, w.L, b + 3.5, t, [op(u, 1.5, b + 4.4, b + 5.9, frame=WHITE, nx=3, nz=1) for u in spread(w.L, 2.5, .5)])
        else:
            rect(w, K + "yellow", 0, w.L, b - 1.2, t)
    roof_flat(r, t, "#6f6250")


@model
def parade_e():
    """Post-war parade, Military Road to the High Street: window bands, concrete frame, deep canopy. Three plots as one."""
    r = [(-405.2, 717.6), (-420.8, 746.6), (-418.1, 750.7), (-416.9, 751.3), (-407.3, 756.0), (-399.7, 760.2), (-393.8, 748.8), (-389.5, 742.7),
         (-370.9, 722.3), (-378.9, 714.1), (-384.7, 708.2), (-391.2, 715.7), (-396.4, 722.2)]
    b, t = 5.0, 15.2
    con, peb = K + "frame", K + "pebble"
    names = ["JEWELLER", "CLOTHES", "", "TOYS", "", "SPORTS", "", "FASHION"]
    ni = 0
    for w in edges(r):
        mx, mz = w.a[0] + w.d[0] * w.L / 2, w.a[1] + w.d[1] * w.L / 2
        front = w.n[0] < -.5 and mz > 719 or (w.n[1] > .5 and mz > 746)
        if not front:
            north = w.n[1] < -.2 and mx < -396 and mz < 722
            rect(w, K + "ware" if mz < 724 and mx < -384 else peb, 0, w.L, b - 1.4, t)
            if north:                                   # patterned tile panels on the top storey of the gable
                for k in range(int(w.L / 1.6)):
                    rect(w, "#7fa39f" if k % 2 else "#93b3ae", .5 + k * 1.6, 1.9 + k * 1.6, b + 7.4, b + 9.4, .05)
            continue
        n = max(1, round(w.L / 5.4))
        p = w.L / n
        wall(w, con, 0, w.L, b - 1.2, b + 3.3, [op(p * (k + .5), p - .5, b + .02, b + 3.1, "shop", frame="#8a8d90", nx=3, nz=1, col="#4a4c50", riser=.3) for k in range(n)] if w.L > 3 else [])
        rect(w, con, 0, w.L, b + 3.3, b + 4.28)             # the wall runs on behind the fascia boards
        for k in range(n if w.L > 3 else 0):
            bx(w, ["#26324f", "#5a2430", "#2a2c30", "#2f3a35"][(ni + k) % 4], p * k + .2, p * (k + 1) - .2, b + 3.3, b + 4.0, 0, .12)
            nm = names[(ni + k) % len(names)]
            if nm:
                sign(nm, w, p * (k + .5), b + 3.65, .15, .4, "#f0eee6", p - 1.4)
        ni += n
        bx(w, con, 0, w.L, b + 4.0, b + 4.28, 0, 1.9)       # deep flat canopy
        wall(w, peb, 0, w.L, b + 4.28, t)
        for y in (b + 5.1, b + 8.0):
            if w.L > 3:
                rect(w, K + "glass", .3, w.L - .3, y, y + 1.55, .04, (0, 0, 0))
                if not G.far:
                    for u in spread(w.L, 1.7, .3):
                        if rnd() < .3:
                            rect(w, K + "glass", u - .7, u + .7, y + .06, y + 1.5, .05, lit(1))
                    for k in range(int(w.L / 1.7) + 1):
                        u = .3 + (w.L - .6) * k / int(w.L / 1.7)
                        bx(w, con, u - .06, u + .06, y, y + 1.55, .04, .16, top=False, bottom=False)
            bx(w, con, 0, w.L, y - .15, y, 0, .14, ends=False)
            bx(w, con, 0, w.L, y + 1.55, y + 1.7, 0, .14, ends=False)
        for u in (0.18, w.L - .18):
            bx(w, con, u - .18, u + .18, b + 4.28, t, 0, .18)
    roof_flat(r, t, con)


# ---------------------------------------------------------------- Medway Street, High Street end
@model
def mansard():
    r = ring(-622.8, 676.9)
    st, br = K + "stonew", K + "red"
    b, e, t = 6.6, 15.4, 18.5
    f = W((-621.4, 692.7), (-622.8, 676.9))
    f = f if f.n[0] < 0 else W(f.b, f.a)
    for w in edges(r):
        if abs(w.L - f.L) < .1 and w.n[0] < 0:
            n = 4
            p = (w.L - 2.2) / n                         # door at the north (left) end
            top = [op(2.2 + p * (k + .5), 1.25, b + 5.1, b + 7.4, frame=WHITE, nz=2, nx=2, sill=st) for k in range(n)]
            gr = [op(2.2 + p * (k + .5), 1.9, b + .9, b + 3.6, frame="#e9e8e2", nx=2, nz=2, arch=.95, dep=.25) for k in range(n)]
            nw = w.P(0, 0)[2] < w.P(w.L, 0)[2]
            if not nw:
                for q in top + gr:
                    q["u0"], q["u1"] = w.L - q["u1"], w.L - q["u0"]
            du = 1.1 if nw else w.L - 1.1
            gr.append(op(du, 1.15, b - .6, b + 2.0, "door", col="#26324f", reveal=st, nx=1, dep=.3))
            wall(w, st, 0, w.L, b - 2.4, b + 4.3, gr)
            wall(w, br, 0, w.L, b + 4.3, e, top)
            for u in (du - .85, du + .85):
                bx(w, st, u - .16, u + .16, b - .7, b + 2.4, 0, .18)
            bx(w, st, du - 1.05, du + 1.05, b + 2.4, b + 2.7, 0, .3)
            for rad, c, o in ((.62, st, .06), (.42, K + "glass", .09)):
                face(c, [w.P(du + rad * math.cos(a * math.tau / 12), b + 3.4 + rad * math.sin(a * math.tau / 12), o) for a in range(12)], w.N, (0, 0, 0) if c != st else None)
            for y, h, o in ((b + 4.2, .3, .16), (e - .4, .4, .3)):
                bx(w, st, 0, w.L, y, y + h, 0, o, ends=False)
            for u in (.25, w.L - .25):
                bx(w, st, u - .25, u + .25, b + 4.5, e - .4, 0, .08)
        else:
            s = w.n[1] > .5
            wall(w, st if s else br, 0, w.L, b - 1.6, b + 4.3, [op(w.L / 2, 1.5, b + .9, b + 3.3, frame=WHITE, arch=.7)] if s and w.L > 3 else [])
            wall(w, br, 0, w.L, b + 4.3, e, [op(w.L / 2, 1.1, b + 5.1, b + 7.4, frame=WHITE, sill=st)] if w.L > 3 and s else [])
            bx(w, st, 0, w.L, e - .4, e, 0, .3, ends=False)
    # mansard with four pedimented dormers
    lo, hi = orient(r), offset(r, -1.3)
    for i in range(len(lo)):
        j = (i + 1) % len(lo)
        w = W(lo[i], lo[j])
        face(K + "slate", [(lo[i][0], e, lo[i][1]), (lo[j][0], e, lo[j][1]), (hi[j][0], t - .5, hi[j][1]), (hi[i][0], t - .5, hi[i][1])], (w.n[0], .5, w.n[1]))
    flat(K + "slate", hi, t - .5)
    for k in range(4):
        u = 1.4 + (f.L - 2.8) * (k + .5) / 4
        bx(f, "#eceae4", u - .7, u + .7, e, e + 1.9, -1.2, -.12)
        rect(f, K + "glass", u - .5, u + .5, e + .25, e + 1.7, -.1, lit())
        rect(f, "#eceae4", u - .03, u + .03, e + .25, e + 1.7, -.08)
        face("#eceae4", [f.P(u - .85, e + 1.9, -.1), f.P(u + .85, e + 1.9, -.1), f.P(u, e + 2.45, -.1)], f.N)
        for s in (-1, 1):
            face(K + "slate", [f.P(u + s * .85, e + 1.9, -.1), f.P(u, e + 2.45, -.1), f.P(u, e + 2.45, -1.3), f.P(u + s * .85, e + 1.9, -1.3)], (f.d[0] * s, 1.5, f.d[1] * s))
    # stone bellcote-like chimney, south end
    x, z = -618.6, 692.6
    box(st, x, z, e, 1.6, 4.0, 1.0, .1)
    box(st, x, z, e + 4.0, 2.0, .3, 1.4, .1)
    box("#1b1c20", x, z, e + 2.4, .7, 1.1, 1.06, .1)
    box(st, x, z, e + 4.3, 1.0, .7, .7, .1)


PLANTER_LOW = [(-641.1, 674.7), (-650.9, 677.5), (-651.2, 676.3), (-641.4, 673.5)]


@model
def low_arched():
    r = ring(-661.3, 701.4)
    br = K + "arch"
    b, e = 6.4, 10.7
    for w in edges(r):
        ops = []
        if w.L > 5:
            us = spread(w.L, 3.6, .6)
            ops = [op(u, 2.1, b + .7, b + 3.5, frame=DARK, nx=3, nz=2, arch=1.0, dep=.28, lit=.5) for u in us]
        wall(w, br, 0, w.L, b - 2.2, e, ops)
        if w.L > 5:
            p = (w.L - 1.2) / len(ops)
            for k in range(len(ops) + 1):
                u = min(max(.6 + p * k, .3), w.L - .3)
                bx(w, br, u - .28, u + .28, b - 2.2, e - .4, 0, .16)
                if not G.far and k % 2:
                    bx(w, "#1b1c1e", u - .05, u + .05, b - 1.0, e - .1, .16, .26, bottom=False)
        bx(w, "#4a443e", -.2, w.L + .2, e - .25, e - .05, 0, .5)
    q = PLANTER_LOW
    for w in edges(q):
        rect(w, K + "low", 0, w.L, 4.0, 5.7)
    flat("#4a382a", q, 5.6)
    parapet(K + "low", q, 5.7, h=.14, o=.05, inn=.24)
    if not G.far:
        for k in range(7):
            p = mix(mix(q[0], q[3], .5), mix(q[1], q[2], .5), (k + .5) / 7)
            blob(["#4b7033", "#5e8040", "#6c7a3c"][k % 3], (p[0], 5.8, p[1]), .55, .42, n=5, m=3)
    quad_roof(K + "tile", [(-661.6, 701.4), (-639.0, 696.0), (-641.4, 684.6), (-665.0, 687.7)], e, 3.0, hip=.22, over=.35)
    quad_roof(K + "tile", [(-638.4, 684.8), (-640.4, 676.7), (-651.0, 679.7), (-648.9, 687.6)], e - .02, 2.2, hip=.3, over=.35)


# ---------------------------------------------------------------- White House, Rats Bay
@model
def white_house():
    r = ring(-403.6, 505.3)
    wh = K + "white"
    b, e = 5.7, 11.3
    ne, se = edge(r, -384.5, 504), edge(r, -391.5, 514.8)
    for w in edges(r):
        ops = []
        if w.L > 7:
            us = [w.L * .2, w.L * .8]
            ops += [op(u, .95, b + 3.6, b + 4.9, frame=WHITE, sill="#d6d6d0") for u in us] + [op(us[0], .95, b + .9, b + 2.4, frame=WHITE, sill="#d6d6d0")]
        if 3 < w.L < 5 and w.n[0] > .55 and w.a[1] < 512:  # two arched openings at the north end
            ops = [op(w.L * k, 1.1, b + .1, b + 2.4, "blank", col="#2b2c2e", reveal=wh, arch=.54, dep=.3) for k in (.27, .73)]
        elif w.L > 5 and w.n[0] > .55 and w.a[1] < 512:   # front door with rail and steps
            ops = [op(w.L * .22, .85, b + 3.7, b + 4.9, frame=WHITE), op(w.L * .5, 1.05, b + .3, b + 2.5, "door", col="#17181b", reveal=wh, nx=1)]
            c = w.P(w.L * .5, 0, .6)
            bx(w, "#b9b6ae", w.L * .5 - .8, w.L * .5 + .8, b - .8, b + .28, 0, 1.0)
            bx(w, "#b9b6ae", w.L * .5 - .8, w.L * .5 + .8, b - .8, b + .02, 1.0, 1.4)
            for u in (w.L * .5 - .75, w.L * .5 + .75):
                bx(w, "#17181b", u - .025, u + .025, b + 1.1, b + 1.16, 0, 1.4)
                bx(w, "#17181b", u - .025, u + .025, b - .3, b + 1.1, 1.34, 1.4)
        if w.L > 5 and w.n[0] < -.5:                       # west side not seen: two small windows, as on the other sides
            ops = [op(w.L * .5, .95, b + 3.6, b + 4.9, frame=WHITE, sill="#d6d6d0")] + ([op(w.L * .5, .95, b + .9, b + 2.4, frame=WHITE, sill="#d6d6d0")] if w.a[1] < 512 and w.b[1] < 512 else [])
        wall(w, wh, 0, w.L, b - 1.4, e, sorted(ops, key=lambda q: q["u0"]))
        if not G.far:
            rect(w, "#3a3b3d", 0, w.L, b - 1.4, b - .1, .03)
    q = [(-403.6, 505.3), (-397.7, 518.3), (-382.2, 509.8), (-387.2, 498.6)]
    quad_roof(K + "slate", [q[1], q[2], q[3], q[0]], e, 2.6, hip=.3, over=.4)
    box(wh, -396.2, 508.6, e + .8, 1.0, 2.6, .7, .5)


@model
def pumping():
    """Rats Bay Pumping Station: orange-red brick, low stepped brown roof, open in the middle with rusty frames (2017 and
    Apr 2026 notes). Its fronts were not seen near by, so the window openings are plain guesses."""
    r = ring(-503.2, 527.9)
    br = K + "tower"
    b, e = 4.2, 12.4
    for w in edges(r):
        ops = [op(u, 1.3, b + 2.6, b + 5.4, frame=DARK, nx=2, nz=3, sill=K + "sill") for u in spread(w.L, 4.6, 1.2)] if w.L > 8 else []
        wall(w, br, 0, w.L, b - 1.6, e, ops)
        bx(w, K + "sill", 0, w.L, e - .3, e, 0, .15, ends=False)
    roof_flat(r, e, K + "sill", K + "brownroof")
    # one low step up over the river half, its top open
    q = [(-516.4, 546.2), (-503.6, 530.2), (-496.6, 535.6), (-509.4, 551.0)]
    i = offset(q, -.9)
    for w in edges(q):
        rect(w, K + "brownroof", 0, w.L, e - .4, e + 1.1)
    for a, w in zip(range(4), [W(orient(q)[k], orient(q)[(k + 1) % 4]) for k in range(4)]):
        o, n = orient(q), (a + 1) % 4
        face(K + "brownroof", [(o[a][0], e + 1.1, o[a][1]), (o[n][0], e + 1.1, o[n][1]), (i[n][0], e + 1.1, i[n][1]), (i[a][0], e + 1.1, i[a][1])], UP)
        face("#5a3c2a", [(i[a][0], e - .3, i[a][1]), (i[n][0], e - .3, i[n][1]), (i[n][0], e + 1.1, i[n][1]), (i[a][0], e + 1.1, i[a][1])], neg(w.N))
    flat("#2c2622", i, e - .28)
    if not G.far:
        long = i if math.dist(i[0], i[1]) > math.dist(i[1], i[2]) else i[1:] + i[:1]
        for k in range(1, 8):                               # rusty-brown frames across the opening
            a, d = mix(long[0], long[1], k / 8), mix(long[3], long[2], k / 8)
            w = W(a, d)
            bx(w, "#8a4a2a", 0, w.L, e + .7, e + .95, -.1, .1, ends=False)
        w = W(mix(long[0], long[3], .5), mix(long[1], long[2], .5))
        bx(w, "#7a3f24", 0, w.L, e + .45, e + .7, -.12, .12, ends=False)


# ---------------------------------------------------------------- bus station
def canopy(r, under, cols, lights=True):
    r = orient(r)
    if G.far:
        r = r[::2]
    rim, so = "#6d7c88", K + "soffit"
    a, b, c = r, offset(r, -.55), offset(r, -1.1)
    n = len(r)
    lv = lambda p, y: (p[0], y, p[1])
    for i in range(n):
        j = (i + 1) % n
        w = W(a[i], a[j])
        N = w.N
        face(rim, [lv(c[i], under), lv(c[j], under), lv(a[j], under + .5), lv(a[i], under + .5)], (N[0], -.6, N[2]))
        face(rim, [lv(a[i], under + .5), lv(a[j], under + .5), lv(a[j], under + .85), lv(a[i], under + .85)], N)
        face("#cfd2cf", [lv(a[i], under + .85), lv(a[j], under + .85), lv(b[j], under + 1.0), lv(b[i], under + 1.0)], (N[0] * .2, 1, N[2] * .2))
    flat(so, c, under, False)
    flat("#665040", b, under + 1.0)
    cx, cz = sum(p[0] for p in r) / n, sum(p[1] for p in r) / n
    if not G.far:
        for i in range(0, n, 2):                       # small round lights in the soffit
            for k in (.42, .78):
                x, z = cx + (c[i][0] - cx) * k, cz + (c[i][1] - cz) * k
                face(K + "lamp", [(x + .14 * math.cos(q * math.tau / 6), under - .02, z + .14 * math.sin(q * math.tau / 6)) for q in range(6)], neg(UP), (1, .95, .8))
    gr = "#5fae2e"
    for (x, z, g, ang) in cols:
        yf = under - 1.9
        tube(gr, (x, g - .3, z), (x, yf, z), .17, .14, n=5 if G.far else 8)
        for k in range(2 if G.far else 4):             # the fork
            t = ang + k * math.tau / (2 if G.far else 4)
            tube(gr, (x, yf - .05, z), (x + 1.5 * math.cos(t), under + .02, z + 1.5 * math.sin(t)), .11, .07, n=4 if G.far else 6)
        if not G.far:
            box("#8b8f92", x, z, g - .1, .7, .14, .7, ang)


@model
def bus_station():
    r1, r2 = ring(*SHEL[0]), ring(*SHEL[1])
    ax = (.46, -.89)
    canopy(r1, 10.6, [(-400.6 + ax[0] * s, 577.0 + ax[1] * s, 4.8, .5) for s in (-8, 0, 8)])
    ay = (.72, -.69)
    canopy(r2, 10.6, [(-383 + ay[0] * s, 543.5 + ay[1] * s, 4.75, .3) for s in (-6, 6)])
    # small round shelter: seen only on the map, kept plain
    r3 = ring(-408.0, 592.5)
    q = offset(r3, 0)
    if G.far:
        q = q[::2]
    prism("#6d7c88", q, 8.0, 8.4, bottom=True)
    tube("#8b8f92", (-407, 4.7, 596.6), (-407, 8.0, 596.6), .2, .16, n=8)
    # long curved shelter: thin grey roof with a rounded edge on leaning red struts, notice boards behind
    r4 = orient(ring(-395.1, 522.1))
    e0, e1 = offset(r4, .5), offset(r4, .25)
    for i in range(len(r4)):
        j = (i + 1) % len(r4)
        if math.dist(e0[i], e0[j]) < .05:
            continue
        w = W(e0[i], e0[j])
        lv = lambda p, y: (p[0], y, p[1])
        face("#8b9094", [lv(e1[i], 8.15), lv(e1[j], 8.15), lv(e0[j], 8.27), lv(e0[i], 8.27)], (w.n[0], -.8, w.n[1]))
        face("#8b9094", [lv(e0[i], 8.27), lv(e0[j], 8.27), lv(e1[j], 8.42), lv(e1[i], 8.42)], (w.n[0], .8, w.n[1]))
    flat("#8b9094", e1, 8.42)
    flat("#aeb3b6", e1, 8.15, False)
    line = [(-399.6, 526.0), (-406.0, 532.0), (-410.6, 538.0), (-413.6, 545.2), (-417.6, 552.8), (-421.6, 560.6), (-425.0, 568.0), (-427.0, 575.4), (-428.1, 583.0)]
    for i, p in enumerate(line):
        q = line[min(i + 1, len(line) - 1)] if i < len(line) - 1 else p
        pr = line[i - 1] if i else p
        dx, dz = q[0] - pr[0], q[1] - pr[1]
        L = math.hypot(dx, dz)
        dx, dz = dx / L, dz / L
        s = 1 if i % 2 else -1
        tube("#c4392f", (p[0] - dx * .55 * s, 4.7, p[1] - dz * .55 * s), (p[0] + dx * .55 * s, 8.2, p[1] + dz * .55 * s), .11, .09, n=5 if G.far else 8)
        if i in (2, 4, 6) and not G.far:                 # notice boards
            a = math.atan2(dz, dx)
            x, z = p[0] - dz * .2 + dx * 2.2, p[1] + dx * .2 + dz * 2.2
            box("#2f4f7a", x, z, 5.1, 1.5, 2.0, .08, a)
            box("#e4e6e4", x, z, 5.5, 1.3, 1.35, .12, a)


SHEL = [(-409.6, 579.6), (-394.2, 553.5)]


@model
def bus_things():
    """Stand signs, seats, bins, draught screens, tall lamps and guarded trees round the two canopies."""
    # stands along the outer sides of the oval canopies: (x, z, angle of the kerb)
    for x, z, a in STANDS:
        ux, uz = math.cos(a), math.sin(a)
        g = GH(x, z)
        box("#9aa0a4", x, z, g - .1, .12, 3.0, .12, a)
        box("#2457a5", x, z, g + 1.0, .55, 1.6, .07, a)
        box("#dfe9ee", x, z, g + 2.65, .6, .42, .05, a)
        sx, sz = x + ux * 2.0, z + uz * 2.0
        for k in range(3):                              # perforated steel seats
            px, pz = sx + ux * k * .62, sz + uz * k * .62
            box("#a4a9ad", px, pz, g + .42, .54, .05, .45, a)
            box("#a4a9ad", px - uz * -.2, pz - ux * .2, g + .47, .54, .42, .04, a)
        for k in (0, 2):
            box("#6c7276", sx + ux * k * .62, sz + uz * k * .62, g - .1, .06, .52, .3, a)
    for x, z in BINS:
        g = GH(x, z)
        tube("#24402f", (x, g - .05, z), (x, g + 1.05, z), .27, .27, n=8, cap=True)
    for x, z, a in SCREENS:
        g = GH(x, z)
        box(K + "clear", x, z, g + .25, 2.6, 1.75, .03, a)
        for s in (-1, 0, 1):
            box("#8b8f92", x + math.cos(a) * 1.3 * s, z + math.sin(a) * 1.3 * s, g - .1, .06, 2.15, .06, a)
    for x, z in LAMPS:
        g = GH(x, z)
        tube("#1b1c1e", (x, g - .3, z), (x, g + 8.0, z), .11, .06, n=6)
        tube("#1b1c1e", (x, g - .1, z), (x, g + 1.2, z), .17, .15, n=8)
        for s in (-1, 1):
            box("#1b1c1e", x + s * .55, z, g + 7.95, 1.1, .08, .16)
            face(K + "lamp", [(x + s * .95 + a, g + 7.94, z + b) for a, b in ((-.25, -.1), (.25, -.1), (.25, .1), (-.25, .1))], neg(UP), (1, .9, .72))
    for x, z in TREES:
        guard_tree(x, z, GH(x, z), hoops=True)


def guard_tree(x, z, g, hoops=False, h=5.2):
    s = hash_((x, z))
    if not G.far:
        box("#4a4d50", x, z, g - .06, 1.5, .1, 1.5, .4)
    tube("#5a4a3a", (x, g - .2, z), (x + .1 * s, g + h * .55, z), .09, .06, n=5)
    if G.far:
        blob("#46692f", (x, g + h * .72, z), 1.35, h * .32, n=5, m=3)
        return
    for k in range(4):
        t = k * math.tau / 4 + s * 6
        blob(("#45682e", "#507434", "#3f602c")[k % 3], (x + .55 * math.cos(t), g + h * (.62 + .07 * (k % 2)), z + .55 * math.sin(t)), .8, h * .18, n=6, m=4)
    blob("#557a38", (x + .1, g + h * .84, z), .75, h * .18, n=6, m=4)
    for k in range(6):
        t = k * math.tau / 6
        tube("#1b1c1e", (x + .3 * math.cos(t), g, z + .3 * math.sin(t)), (x + .34 * math.cos(t), g + 1.7, z + .34 * math.sin(t)), .018, n=3)
    if hoops:
        for y in (.35, 1.0, 1.65):
            for k in range(6):
                t, u = k * math.tau / 6, (k + 1) * math.tau / 6
                tube("#1b1c1e", (x + .33 * math.cos(t), g + y, z + .33 * math.sin(t)), (x + .33 * math.cos(u), g + y, z + .33 * math.sin(u)), .02, n=3)


# ---------------------------------------------------------------- street things
@model
def street_things():
    for x, z, a, L in PLANTERS:                           # rust-coloured metal planters with young trees
        g = GH(x, z)
        prism("#8a4b2c", [(x + (u * math.cos(a) - v * math.sin(a)), z + (u * math.sin(a) + v * math.cos(a))) for u, v in ((-L / 2, -.7), (L / 2, -.7), (L / 2, .7), (-L / 2, .7))], g - .3, g + .75, "#3b2f24")
        guard = hash_((x, z))
        tube("#5a4a3a", (x, g + .6, z), (x, g + 2.6, z), .06, .04, n=5)
        blob("#4a6d31", (x, g + 3.1, z), .85, .8, n=6, m=4)
        blob("#567a39", (x + .15, g + 3.9, z - .1), .65, .8, n=6, m=4)
        for s in (-1, 1):
            blob("#3f602c", (x + math.cos(a) * s * L * .3, g + .95, z + math.sin(a) * s * L * .3), .5, .35, n=5, m=3)
    for x0, z0, x1, z1 in BEDS:                          # low shrub beds with bark
        w = W((x0, z0), (x1, z1))
        n = max(2, int(w.L / 1.3))
        q = [w.P(0, 0, -.8), w.P(w.L, 0, -.8), w.P(w.L, 0, .8), w.P(0, 0, .8)]
        g = max(GH(p[0], p[2]) for p in q)
        prism("#8d8a84", [(p[0], p[2]) for p in q], g - .5, g + .1, "#4a382a")
        for k in range(n):
            p = w.P(w.L * (k + .5) / n, 0, (hash_((k, x0)) - .5) * .8)
            blob(["#4b7033", "#5e8040", "#6c7a3c"][k % 3], (p[0], g + .25, p[2]), .5, .38, n=5, m=3)
    for pts in WALLS:                                   # low red brick walls
        for a, b in zip(pts, pts[1:]):
            w = W(a, b)
            n = max(1, int(w.L / 4))
            for k in range(n):
                u0, u1 = w.L * k / n, w.L * (k + 1) / n
                p = [w.P(u, 0) for u in (u0, u1)]
                g0, g1 = GH(p[0][0], p[0][2]), GH(p[1][0], p[1][2])
                for o, h in ((.14, w.N), (-.14, neg(w.N))):
                    face(K + "low", [w.P(u0, g0 - .4, o), w.P(u1, g1 - .4, o), w.P(u1, g1 + .8, o), w.P(u0, g0 + .8, o)], h)
                face(K + "sill", [w.P(u0, g0 + .8, -.18), w.P(u1, g1 + .8, -.18), w.P(u1, g1 + .8, .18), w.P(u0, g0 + .8, .18)], UP)
    for pts in FENCES:                                  # grey palisade fence
        for a, b in zip(pts, pts[1:]):
            w = W(a, b)
            n = max(1, int(w.L / 2.75))
            for k in range(n + 1):
                p = w.P(w.L * k / n, 0)
                g = GH(p[0], p[2])
                box("#7c8184", p[0], p[2], g - .2, .08, 2.3, .08)
            for k in range(n):
                u0, u1 = w.L * k / n, w.L * (k + 1) / n
                p = [w.P(u, 0) for u in (u0, u1)]
                g = [GH(q[0], q[2]) for q in p]
                for y in (.4, 1.6):
                    face("#7c8184", [w.P(u0, g[0] + y, 0), w.P(u1, g[1] + y, 0), w.P(u1, g[1] + y + .06, 0), w.P(u0, g[0] + y + .06, 0)], w.N)
                    face("#7c8184", [w.P(u0, g[0] + y, 0), w.P(u1, g[1] + y, 0), w.P(u1, g[1] + y + .06, 0), w.P(u0, g[0] + y + .06, 0)], neg(w.N))
                if G.far:
                    continue
                m = 9
                for i in range(m):
                    u = u0 + (u1 - u0) * (i + .5) / m
                    gg = g[0] + (g[1] - g[0]) * (i + .5) / m
                    for h in (w.N, neg(w.N)):
                        face("#8d9295", [w.P(u - .035, gg + .05, .01), w.P(u + .035, gg + .05, .01), w.P(u + .035, gg + 1.95, .01), w.P(u, gg + 2.08, .01), w.P(u - .035, gg + 1.95, .01)], h)
    for x, z, a in CABINETS:
        box("#8d9295", x, z, GH(x, z) - .2, 1.3, 1.6, .5, a)
    for x, z in BEACONS:                                # crossing beacons, black and white posts
        g = GH(x, z)
        for k in range(8):
            tube("#1b1c1e" if k % 2 else "#eeeeea", (x, g - .1 + k * .35, z), (x, g + .25 + k * .35, z), .06, n=6)
        blob(K + "beacon", (x, g + 2.9, z), .17, .17, n=7, m=4)
    for x, z in STREETLAMPS:
        g = GH(x, z)
        tube("#c9ccc8", (x, g - .3, z), (x, g + 5.6, z), .08, .05, n=6)
        box("#c9ccc8", x, z, g + 5.6, .55, .1, .25)
        face(K + "lamp", [(x + a, g + 5.59, z + b) for a, b in ((-.2, -.09), (.2, -.09), (.2, .09), (-.2, .09))], neg(UP), (1, .9, .72))
    for x, z in MILTREES:
        guard_tree(x, z, GH(x, z), h=5.6)
    for x, z, a in HOOPS:                               # steel cycle hoops
        for k in range(4):
            px, pz = x - math.sin(a) * k * .9, z + math.cos(a) * k * .9
            g = GH(px, pz)
            c, s = math.cos(a) * .36, math.sin(a) * .36
            tube("#a4a9ad", (px - c, g - .1, pz - s), (px - c, g + .8, pz - s), .025, n=5)
            tube("#a4a9ad", (px + c, g - .1, pz + s), (px + c, g + .8, pz + s), .025, n=5)
            tube("#a4a9ad", (px - c, g + .8, pz - s), (px + c, g + .8, pz + s), .025, n=5)
    for (hx, hz, a) in GATES:                           # iron gate leaves folded back, wheel pattern
        g = GH(hx, hz)
        ux, uz = math.cos(a), math.sin(a)
        P = lambda u, y: (hx + ux * u, g + y, hz + uz * u)
        tube("#6f7578", P(0, -.2), P(0, 2.5), .09, n=6, cap=True)
        blob("#6f7578", P(0, 2.6), .14, .14, n=6, m=4)
        for y in (.25, 2.0):
            tube("#6f7578", P(.05, y), P(2.6, y), .03, n=4)
        tube("#6f7578", P(2.6, .2), P(2.6, 2.05), .035, n=4)
        if not G.far:
            for cu, R in ((.75, .62), (1.95, .62)):
                pt = lambda t: P(cu + R * math.cos(t), 1.12 + R * math.sin(t))
                for k in range(12):
                    tube("#6f7578", pt(k * math.tau / 12), pt((k + 1) * math.tau / 12), .025, n=3)
                for k in range(8):
                    tube("#6f7578", P(cu, 1.12), pt(k * math.tau / 8), .015, n=3)
    for x, z, a in PILLARS:                             # tall slim black sign pillar
        g = GH(x, z)
        box("#17181b", x, z, g - .2, .7, 3.4, .16, a)
        box("#d8dad8", x, z, g + 1.0, .5, 1.5, .18, a)
    for x, z, a, text in PLATES:                        # street name plates on two short posts
        g = GH(x, z)
        L = .34 * len(text) * .55 + .5
        w = W((x - math.cos(a) * L / 2, z - math.sin(a) * L / 2), (x + math.cos(a) * L / 2, z + math.sin(a) * L / 2))
        bx(w, "#f0f0ec", 0, L, g + .55, g + .95, -.03, .03)
        for u in (.2, L - .2):
            bx(w, "#1b1c1e", u - .04, u + .04, g - .2, g + 1.0, -.09, -.03)
        sign(text, w, L / 2, g + .75, .045, .24, "#17181b", L - .2)


# ground under the props: made by tools/lm_sv_chatham_front_ground.gd (run that again if the terrain changes)
import numpy as np
HF = os.path.join(ROOT, "tools", "models", "lm_sv_chatham_front_ground.bin")
_H = np.fromfile(HF, "<f4").reshape(521, 641) if os.path.exists(HF) else None


def GH(x, z):
    u, v = x + 720, z - 440
    a, b = int(u), int(v)
    s, t = u - a, v - b
    return float((_H[b, a] * (1 - s) + _H[b, a + 1] * s) * (1 - t) + (_H[b + 1, a] * (1 - s) + _H[b + 1, a + 1] * s) * t)


STANDS = [(-409.0, 573.0, -1.1), (-407.2, 584.6, -1.35), (-391.6, 570.6, -1.15), (-394.6, 580.6, -1.15), (-393.0, 541.6, -.85), (-379.6, 550.4, -.85), (-387.6, 537.0, -.6), (-374.8, 544.2, -.95)]
BINS = [(-398.0, 562.4), (-404.5, 590.5), (-376.0, 536.5), (-389.0, 551.5)]
SCREENS = [(-400.5, 571.5, -1.09), (-400.0, 582.0, -1.09), (-384.0, 544.6, -.76)]
LAMPS = [(-396.5, 559.8), (-410.5, 586.0), (-368.3, 534.0), (-404.5, 604.5)]
TREES = [(-397.5, 556.6), (-392.6, 559.0), (-405.4, 606.0), (-407.6, 609.5), (-396.2, 591.4), (-398.8, 600.6)]
PLANTERS = [(-535.2, 628.6, -.1, 3.0), (-493.2, 624.6, 1.1, 2.6), (-469.2, 627.6, .2, 3.0), (-443.6, 631.4, .15, 3.0)]
BEDS = [(-541.5, 631.0, -537.5, 630.2), (-466.5, 628.4, -459.0, 629.2), (-455.5, 629.8, -447.0, 630.8)]
WALLS = [[(-517.0, 640.8), (-490.0, 639.6)], [(-483.0, 638.8), (-464.0, 641.8)]]
FENCES = [[(-449.5, 645.6), (-438.0, 650.0)]]
CABINETS = [(-446.5, 647.6, .36)]
BEACONS = [(-634.4, 679.4), (-626.0, 684.0)]
STREETLAMPS = []
MILTREES = [(-391.4, 684.4), (-398.4, 697.4), (-405.4, 710.6), (-412.3, 723.2), (-418.8, 735.4)]
HOOPS = [(-401.6, 687.4, .49)]
GATES = [(-392.0, 667.2, 2.06), (-383.0, 672.0, 2.06)]
PILLARS = [(-387.8, 678.1, .49)]
PLATES = []


def finish(sel):
    out = ROOT + "/assets/models/"
    info = {}
    for nm, fn in MODELS.items():
        if sel and nm not in sel:
            continue
        rec = {}
        for far in (False, True):
            start(far)
            kit.G.signs = [] if not far else kit.G.signs
            fn()
            if not far:
                rec["signs"] = kit.G.signs
            f = K + nm + ("_far" if far else "") + ".glb"
            write(out + f, {nm: dict(kit.G.parts)})
            rec["far" if far else "near"] = tris()
            if not far:
                pts = [p for q in kit.G.parts.values() for p in q[0]]
                rec["box"] = [round(f_(p[i] for p in pts), 2) for f_ in (min, max) for i in range(3)]
            rec["surf_far" if far else "surf"] = len(kit.G.parts)
        info[nm] = rec
        print("%-14s near %6d (%d surfaces)  far %5d (%d)" % (nm, rec["near"], rec["surf"], rec["far"], rec["surf_far"]))
    p = os.path.join(ROOT, "tools", "models", "lm_sv_chatham_front.json")
    old = json.load(open(p)) if os.path.exists(p) else {}
    old.update(info)
    json.dump(old, open(p, "w", newline="\n"), indent=0)


# collision: the mapped outline(s) of each model, [first point, foot, top]
FOOT = dict(
    pioneer=[(-479.6, 610.2, 2.6, 29.9)], sterlet=[(-526.5, 623.6, 2.5, 26.4)], ardent=[(-498.1, 592.6, 2.6, 26.9)], orion=[],
    conway=[(-569.6, 596.0, 2.7, 26.2)], store=[(-575.0, 592.5, 3.2, 11.9)], warehouse=[(-505.9, 695.1, 3.4, 14.6)], mountbatten=[(-384.7, 708.2, 2.7, 49.2)],
    podium=[], corner=[(-417.2, 668.3, 3.2, 15.6)], parade_w=[(*q[0], 3.3, 15.4) for q in PARADE], stone_corner=[],
    cream_shop=[(-395.3, 698.3, 3.2, 11.6)], brown_shop=[(-401.3, 710.3, 3.2, 11.3)], parade_e=[(-405.2, 717.6, 3.4, 15.2), (-416.9, 751.3, 3.4, 15.2), (-407.3, 756.0, 3.2, 15.2)],
    mansard=[(-622.8, 676.9, 4.4, 15.4)], low_arched=[(-661.3, 701.4, 4.2, 10.7)], white_house=[(-403.6, 505.3, 4.3, 11.3)], pumping=[(-503.2, 527.9, 2.4, 12.4)],
    bus_station=[], bus_things=[], street_things=[])
_c1, _c2 = (-435.7, 738.2), (-433.2, 738.1)
_pe, _ps = mix(_c2, (-419.6, 715.5), 1 / 6), mix(_c1, (-449.0, 730.4), 1 / 4)
STONE = [(-449.0, 730.4), _ps, (_pe[0] + _ps[0] - (_c1[0] + _c2[0]) / 2, _pe[1] + _ps[1] - (_c1[1] + _c2[1]) / 2), _pe, (-419.6, 715.5), (-428.2, 710.5), (-434.7, 706.6)]
SHAPE = dict(stone_corner=[(3.4, 16.6, STONE)] + [(3.4, 8.3, [(x - .2, z - .2), (x + .2, z - .2), (x + .2, z + .2), (x - .2, z + .2)]) for x, z in ((-435.2, 737.6), (-433.6, 737.4))], orion=[(2.6, 16.9, ORION)], podium=[(2.7, 17.3, podium_solid())], low_arched=[(4.0, 5.7, PLANTER_LOW)])      # outlines that are not the map's


def num(v):
    return ("%.2f" % v).rstrip("0").rstrip(".") if v % 1 else "%.1f" % v


def script(info):
    """Writes scripts/lm_sv_chatham_front.gd from the text file beside this one."""
    here = os.path.dirname(os.path.abspath(__file__))
    t = open(here + "/lm_sv_chatham_front.gd.txt", encoding="utf-8").read()
    mats = "\n".join('\t"%s": ["%s", %s, "%s"],' % (k[len(K):], *v) for k, v in kit.MATS.items())
    signs = []
    for nm, rec in info.items():
        if rec["signs"]:
            signs.append('\t"%s": [\n%s\n\t],' % (nm, "\n".join('\t\t["%s", %s, "%s", %s],' % (q[0], ", ".join(str(v) for v in q[1:7]), q[7], round(q[8], 2)) for q in rec["signs"])))
    low = []
    def pts(r):
        return ", ".join("%.1f, %.1f" % p for p in r)
    for x, z, a, L in PLANTERS:
        g = GH(x, z)
        low.append([g - .3, g + .75, [(x + u * math.cos(a) - v * math.sin(a), z + u * math.sin(a) + v * math.cos(a)) for u, v in ((-L / 2, -.7), (L / 2, -.7), (L / 2, .7), (-L / 2, .7))]])
    for group, h, o in ((WALLS, .8, .18), (FENCES, 2.0, .06)):
        for line in group:
            for a, b in zip(line, line[1:]):
                w = W(a, b)
                g = [GH(*a), GH(*b), GH(*mix(a, b, .5))]
                q = [w.P(0, 0, -o), w.P(w.L, 0, -o), w.P(w.L, 0, o), w.P(0, 0, o)]
                low.append([min(g) - .4, max(g) + h, [(p[0], p[2]) for p in q]])
    solid = "\n".join("\t[%.2f, %.2f, %s]," % (l, h, ", ".join("%.2f, %.2f" % p for p in q)) for l, h, q in low)
    fact = []
    for nm in MODELS:
        f = [f"[{lo}, {hi}, {pts(ring(x, z))}]" for x, z, lo, hi in FOOT[nm]] + [f"[{lo}, {hi}, " + ", ".join("%.2f, %.2f" % p for p in q) + "]" for lo, hi, q in SHAPE.get(nm, [])]
        fact.append('\t\tfunc(): return _model("%s", %s),' % (nm, "SOLID" if nm == "street_things" else "[" + (",\n\t\t\t").join(f) + "]"))
    for a, b in (("MATS", mats), ("SIGNS", "\n".join(signs)), ("SOLID", solid), ("FACT", "\n".join(fact))):
        t = t.replace("#%s#" % a, b)
    open(ROOT + "/scripts/lm_sv_chatham_front.gd", "w", encoding="utf-8", newline="\n").write(t)


if __name__ == "__main__":
    finish(sys.argv[1:])
    script(json.load(open(os.path.join(ROOT, "tools", "models", "lm_sv_chatham_front.json"))))
