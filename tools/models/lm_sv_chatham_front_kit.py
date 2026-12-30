# Mesh kit for scripts/lm_sv_chatham_front.gd (pure Python 3 + numpy, no Blender): walls with real openings, roofs,
# balconies and small props, written as .glb. World axes as in the game: x east, y up, z south, metres.
# Material names are game keys (Landmarks / LmChatham.TEX), lm_sv_chatham_front_* keys the script registers, or "#rrggbb" flat paint,
# which is written as vertex colour under the single material lm_sv_chatham_front_paint.
import math, json, struct
import numpy as np

UP = (0.0, 1.0, 0.0)
K = "lm_sv_chatham_front_"
# brick, stone and roof surfaces: key -> (photo texture, repeats per metre, average colour)
MATS = {K + k: v for k, v in dict(
    buff=("stock_brick_gemini", 0.78, "#a88a73"), brown=("stock_brick_gemini", 0.78, "#7f6757"), conway=("stock_brick_gemini", 0.78, "#99705a"),
    shed=("stock_brick_gemini", 0.78, "#ae8a60"), ware=("stock_brick_gemini", 0.78, "#7b4f3c"), warebuff=("stock_brick_gemini", 0.78, "#a57c55"),
    tower=("Bricks051", 0.6, "#96483a"), conc=("Concrete048", 0.4, "#b9b6ae"), sill=("Concrete048", 0.4, "#b7b2a6"),
    pink=("Plaster001", 0.5, "#dca98f"), cream=("Plaster001", 0.5, "#dccfb4"), creamr=("Plaster001", 0.5, "#e6dcbb"), white=("Plaster001", 0.5, "#ececea"),
    creambr=("stock_brick_gemini", 0.78, "#cbbda4"), dkred=("Bricks051", 0.6, "#8c4a3a"), orange=("stock_brick_gemini", 0.78, "#a4694d"),
    stone=("Concrete048", 0.35, "#a89a84"), stonew=("Concrete048", 0.35, "#d6d2c8"), yellow=("stock_brick_gemini", 0.78, "#8d765a"),
    red=("Bricks051", 0.6, "#9c4a35"), arch=("Bricks097", 0.6, "#94604a"), pebble=("Plaster001", 0.4, "#77726a"), frame=("Concrete048", 0.4, "#a5a29a"),
    low=("Bricks051", 0.6, "#8f4a38"), tile=("clay_roof_tiles_02", 0.5, "#6b5f55"), slate=("roof_slates_02", 0.4, "#55565a"),
    felt=("Concrete048", 0.3, "#6d6e6c"), palefelt=("Concrete048", 0.3, "#848684"), greybr=("stock_brick_gemini", 0.78, "#6d5f54"), brownroof=("Concrete048", 0.3, "#69503d"), soffit=("weatherboard_gemini", 0.6, "#a9713f")).items()}


class G:                      # the model being made
    far = False
    parts = {}
    signs = []
    seed = 1


def start(far):
    G.far, G.parts, G.seed = far, {}, 7


def rnd():
    G.seed = (G.seed * 1103515245 + 12345) & 0x7fffffff
    return (G.seed >> 8) / 8388608.0


def _hex(c):
    return tuple(int(c[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def face(key, pts, hint, col=None):
    """A flat convex polygon facing `hint` (a direction)."""
    n = cross(sub(pts[1], pts[0]), sub(pts[2], pts[0]))
    L = math.sqrt(dot(n, n))
    if L < 1e-9 and len(pts) > 3:
        n = cross(sub(pts[2], pts[0]), sub(pts[3], pts[0]))
        L = math.sqrt(dot(n, n))
    if L < 1e-9:
        return
    n = (n[0] / L, n[1] / L, n[2] / L)
    if dot(n, hint) < 0:
        pts = pts[::-1]
        n = (-n[0], -n[1], -n[2])
    if G.far and key in MATS:        # far models: one plain painted surface for walls and roofs
        key = MATS[key][2]
    if key[0] == "#":
        col, key = _hex(key), "lm_sv_chatham_front_paint"
    p = G.parts.setdefault(key, ([], [], []))
    c = col or (0.0, 0.0, 0.0)
    for i in range(1, len(pts) - 1):
        for q in (pts[0], pts[i], pts[i + 1]):
            p[0].append(q); p[1].append(n); p[2].append(c)


def tris():
    return sum(len(p[0]) // 3 for p in G.parts.values())


# ---------------------------------------------------------------- walls
class W:
    """A wall from a to b (x, z), left to right as seen from outside."""
    def __init__(s, a, b):
        s.a, s.b = a, b
        s.L = math.hypot(b[0] - a[0], b[1] - a[1])
        s.d = ((b[0] - a[0]) / s.L, (b[1] - a[1]) / s.L)
        s.n = (-s.d[1], s.d[0])
        s.N = (s.n[0], 0.0, s.n[1])
        s.D = (s.d[0], 0.0, s.d[1])

    def P(s, u, y, o=0.0):
        return (s.a[0] + s.d[0] * u + s.n[0] * o, y, s.a[1] + s.d[1] * u + s.n[1] * o)


def neg(v): return (-v[0], -v[1], -v[2])


def orient(ring):
    """The ring turned so that every edge has its outside on the W side."""
    r = [tuple(p) for p in ring]
    if r[0] == r[-1]:
        r = r[:-1]
    s = sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))
    return r[::-1] if s > 0 else r


def edges(ring):
    r = orient(ring)
    return [W(r[i], r[(i + 1) % len(r)]) for i in range(len(r)) if math.dist(r[i], r[(i + 1) % len(r)]) > 0.05]


def rect(w, key, u0, u1, y0, y1, o=0.0, col=None):
    if u1 - u0 > 0.004 and y1 - y0 > 0.004:
        face(key, [w.P(u0, y0, o), w.P(u1, y0, o), w.P(u1, y1, o), w.P(u0, y1, o)], w.N, col)


def bx(w, key, u0, u1, y0, y1, o0, o1, ends=True, top=True, bottom=True):
    """A box standing on the wall face."""
    rect(w, key, u0, u1, y0, y1, o1)
    if ends:
        for u, h in ((u0, neg(w.D)), (u1, w.D)):
            face(key, [w.P(u, y0, o0), w.P(u, y0, o1), w.P(u, y1, o1), w.P(u, y1, o0)], h)
    if top:
        face(key, [w.P(u0, y1, o0), w.P(u1, y1, o0), w.P(u1, y1, o1), w.P(u0, y1, o1)], UP)
    if bottom:
        face(key, [w.P(u0, y0, o0), w.P(u1, y0, o0), w.P(u1, y0, o1), w.P(u0, y0, o1)], neg(UP))


LIT = [(1.0, .78, .5), (1.0, .86, .64), (.95, .9, .78), (1.0, .7, .4)]


def lit(p=0.34):
    if rnd() > p:
        return (0.0, 0.0, 0.0)
    c = LIT[int(rnd() * 3.99)]
    k = 0.55 + 0.45 * rnd()
    return (c[0] * k, c[1] * k, c[2] * k)


def op(u, w, y0, y1, style="win", **k):
    d = dict(u0=u - w / 2, u1=u + w / 2, y0=y0, y1=y1, style=style, frame="#e9e8e2", nx=2, nz=2, dep=0.14, arch=0.0,
             sill=None, reveal=None, col="#22242a", lit=0.34, fw=0.07)
    d.update(k)
    return d


def _arc(q, n=8):
    """Head points of an opening, left to right."""
    u0, u1, y1, r = q["u0"], q["u1"], q["y1"], q["arch"]
    if r <= 0.01:
        return [(u0, y1), (u1, y1)]
    h = (u1 - u0) / 2
    R = (h * h + r * r) / (2 * r)
    a = math.asin(min(1.0, h / R)) if r <= h + 1e-6 else math.pi / 2
    um, yc = (u0 + u1) / 2, y1 - R
    n = 4 if G.far else n
    return [(um + R * math.sin(-a + 2 * a * i / n), yc + R * math.cos(-a + 2 * a * i / n)) for i in range(n + 1)]


def wall(w, key, u0, u1, y0, y1, ops=(), o=0.0):
    """A wall face with openings; those sharing one u range may stand above each other."""
    if G.far:
        rect(w, key, u0, u1, y0, y1, o)
        for q in ops:
            fill_far(w, q, o)
        return
    if len({(round(q["u0"], 3), round(q["u1"], 3)) for q in ops}) > 1:      # storeys whose openings differ: one wall each
        rows = []
        for q in sorted(ops, key=lambda q: q["y0"]):
            if rows and q["y0"] < rows[-1][1]:
                rows[-1][1] = max(rows[-1][1], q["y1"]); rows[-1][2].append(q)
            else:
                rows.append([q["y0"], q["y1"], [q]])
        if len(rows) > 1:
            us = [frozenset((round(q["u0"], 3), round(q["u1"], 3)) for q in r[2]) for r in rows]
            if any(a != us[0] for a in us):
                cut = [y0] + [(a[1] + b[0]) / 2 for a, b in zip(rows, rows[1:])] + [y1]
                for r, c0, c1 in zip(rows, cut, cut[1:]):
                    wall(w, key, u0, u1, c0, c1, r[2], o)
                return
    cols = {}
    for q in ops:
        cols.setdefault((round(q["u0"], 3), round(q["u1"], 3)), []).append(q)
    at = u0
    for (a, b), qs in sorted(cols.items()):
        if a < at - 0.01 or b > u1 + 0.01:
            raise ValueError("openings overlap or leave the wall: %s %s at %.2f of %.2f" % ((a, b), w.a, at, u1))
        rect(w, key, at, a, y0, y1, o)
        yy = y0
        for q in sorted(qs, key=lambda q: q["y0"]):
            rect(w, key, a, b, yy, q["y0"], o)
            yy = q["y1"]
            head = _arc(q)
            if len(head) > 2:
                for i in range(len(head) - 1):
                    p, r = head[i], head[i + 1]
                    face(key, [w.P(p[0], p[1], o), w.P(r[0], r[1], o), w.P(r[0], yy, o), w.P(p[0], yy, o)], w.N)
            fill(w, q, o, head)
        rect(w, key, a, b, yy, y1, o)
        at = b
    rect(w, key, at, u1, y0, y1, o)


GLASSY = ("win", "shop", "balc")


def fill_far(w, q, o):
    s = q["style"]
    y0, y1 = q["y0"], q["y1"]
    if s == "win":
        rect(w, "lm_sv_chatham_front_glass", q["u0"], q["u1"], y0, y1 - q["arch"] * 0.4, o + 0.04, lit(q["lit"]))
    elif s == "shop":
        rect(w, "lm_sv_chatham_front_shop", q["u0"], q["u1"], y0 + 0.4, y1, o + 0.04, (.55, .5, .42))
    elif s == "balc":
        rect(w, "lm_sv_chatham_front_glass", q["u0"], q["u1"], y0 + 1.05, y1, o + 0.04, lit(q["lit"]))
        rect(w, q["col"], q["u0"], q["u1"], y0, y0 + 1.05, o + 0.05)
    else:
        rect(w, q["col"], q["u0"], q["u1"], y0, y1 - q["arch"] * 0.4, o + 0.04)


def fill(w, q, o, head):
    a, b, y0, y1, s, d = q["u0"], q["u1"], q["y0"], q["y1"], q["style"], q["dep"]
    i = o - d
    rk = q["reveal"] or q["frame"]
    ys = head[0][1]
    # reveals, floor and soffit
    face(rk, [w.P(a, y0, o), w.P(a, ys, o), w.P(a, ys, i), w.P(a, y0, i)], w.D)
    face(rk, [w.P(b, y0, o), w.P(b, ys, o), w.P(b, ys, i), w.P(b, y0, i)], neg(w.D))
    face(rk, [w.P(a, y0, o), w.P(b, y0, o), w.P(b, y0, i), w.P(a, y0, i)], UP)
    for k in range(len(head) - 1):
        p, r = head[k], head[k + 1]
        nu = (r[1] - p[1], -(r[0] - p[0]))
        face(rk, [w.P(p[0], p[1], o), w.P(r[0], r[1], o), w.P(r[0], r[1], i), w.P(p[0], p[1], i)],
             (w.d[0] * nu[0], nu[1], w.d[1] * nu[0]))
    if s == "open":                       # a hole right through: the caller builds what is behind it
        return
    if s in ("win", "balc", "shop"):
        c = lit(q["lit"]) if s != "shop" else (.62, .55, .45)
        g = "lm_sv_chatham_front_glass" if s != "shop" else "lm_sv_chatham_front_shop"
        yb = y0 + (q.get("riser", 0.45) if s == "shop" else 0.0)
        if s == "shop" and yb > y0:
            rect(w, q["col"], a, b, y0, yb, i + 0.02)
        face(g, [w.P(a, yb, i), w.P(b, yb, i)] + [w.P(u, y, i) for u, y in head[::-1]], w.N, c)
        f, t = q["frame"], q["fw"]
        if t <= 0 and s == "win":
            return
        z = i + 0.035
        rect(w, f, a, a + t, yb, ys, z); rect(w, f, b - t, b, yb, ys, z)
        rect(w, f, a, b, yb, yb + t, z)
        if len(head) == 2:
            rect(w, f, a, b, y1 - t, y1, z)
        for k in range(1, q["nx"]):
            u = a + (b - a) * k / q["nx"]
            rect(w, f, u - t * .4, u + t * .4, yb, y1 - 0.03 if len(head) > 2 else y1, z)
        for k in range(1, q["nz"]):
            y = yb + (ys - yb if len(head) > 2 else y1 - yb) * k / q["nz"]
            rect(w, f, a, b, y - t * .4, y + t * .4, z)
        if len(head) > 2:
            rect(w, f, a, b, ys - t * .4, ys + t * .4, z)
        if s == "balc":
            rect(w, "lm_sv_chatham_front_gold", a, b, y0 - 0.05, y0 + 1.1, o + 0.03)
            bx(w, "#8d7a30", a, b, y0 + 1.08, y0 + 1.14, o - 0.03, o + 0.05, ends=False)
    else:
        face(q["col"], [w.P(a, y0, i), w.P(b, y0, i)] + [w.P(u, y, i) for u, y in head[::-1]], w.N)
        if s == "door":
            t = 0.05
            for k in range(1, q["nx"]):
                u = a + (b - a) * k / q["nx"]
                rect(w, "#0d0e10", u - 0.015, u + 0.015, y0, ys, i + 0.012)
        elif s == "louvre":
            n = max(2, int((y1 - y0) / 0.24))
            for k in range(n):
                y = y0 + (y1 - y0) * (k + 0.5) / n
                rect(w, q["frame"], a + .06, b - .06, y - 0.03, y + 0.03, i + 0.02)
        elif s == "roller":
            n = int((y1 - y0) / 0.45)
            for k in range(1, n + 1):
                rect(w, "#8b8f92", a, b, y0 + 0.45 * k, y0 + 0.45 * k + 0.04, i + 0.01)
    if q["sill"]:
        bx(w, q["sill"], a - 0.08, b + 0.08, y0 - 0.12, y0, o, o + 0.1, bottom=False)


def grid(w, u0, u1, n, ww, y0, y1, style="win", **k):
    """n evenly spaced openings between u0 and u1."""
    p = (u1 - u0) / n
    return [op(u0 + p * (i + .5), ww, y0, y1, style, **k) for i in range(n)]


# ---------------------------------------------------------------- solids
def tri(ring):
    """Ear clipping; ring of (x, z)."""
    r = list(ring)
    ar = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
    if sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r))) < 0:
        r.reverse()
    out, guard = [], 0
    while len(r) > 3 and guard < 4000:
        guard += 1
        for i in range(len(r)):
            a, b, c = r[i - 1], r[i], r[(i + 1) % len(r)]
            if ar(a, b, c) <= 1e-9:
                if abs(ar(a, b, c)) <= 1e-9:
                    r.pop(i); break
                continue
            if any(ar(a, b, p) >= 0 and ar(b, c, p) >= 0 and ar(c, a, p) >= 0 for p in r if p not in (a, b, c)):
                continue
            out.append((a, b, c)); r.pop(i); break
        else:
            break
    if len(r) == 3:
        out.append(tuple(r))
    return out


def flat(key, ring, y, up=True):
    for t in tri(ring):
        face(key, [(p[0], y, p[1]) for p in t], UP if up else neg(UP))


def prism(key, ring, y0, y1, roof=None, bottom=False):
    for w in edges(ring):
        rect(w, key, 0, w.L, y0, y1)
    flat(roof or key, ring, y1)
    if bottom:
        flat(key, ring, y0, False)


def offset(ring, d):
    """Ring moved outward by d (inward if negative), corners mitred."""
    r = orient(ring)
    n, out = len(r), []
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        w0, w1 = W(a, b), W(b, c)
        m = (w0.n[0] + w1.n[0], w0.n[1] + w1.n[1])
        L = math.hypot(*m) or 1.0
        m = (m[0] / L, m[1] / L)
        k = d / max(0.35, m[0] * w0.n[0] + m[1] * w0.n[1])
        out.append((b[0] + m[0] * k, b[1] + m[1] * k))
    return out


def parapet(key, ring, y, h=0.18, o=0.07, inn=0.35):
    """Coping round a flat roof."""
    a, b = offset(ring, o), offset(ring, -inn)
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        if math.dist(a[i], a[j]) < 0.02:
            continue
        w = W(a[i], a[j])
        rect(w, key, 0, w.L, y - h * .5, y + h * .5)
        face(key, [(a[i][0], y + h * .5, a[i][1]), (a[j][0], y + h * .5, a[j][1]), (b[j][0], y + h * .5, b[j][1]), (b[i][0], y + h * .5, b[i][1])], UP)
        if not G.far:
            face(key, [(b[i][0], y - h * .5, b[i][1]), (b[j][0], y - h * .5, b[j][1]), (b[j][0], y + h * .5, b[j][1]), (b[i][0], y + h * .5, b[i][1])], neg(w.N))


def mix(a, b, t): return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def quad_roof(key, q, y, rise, hip=0.0, over=0.3, gable=None):
    """Pitched roof on four corner points, ridge along edges 0-1 / 2-3. hip: how far (0 to .5 of the length) the ridge
    ends stand in; gable: wall key for the triangles of an unhipped end."""
    q = [tuple(p) for p in q]
    e = offset(q, over)
    # offset() may have turned the ring round or shifted nothing else; put the long pair first again
    if math.dist(e[0], q[0]) > 3 * over + 0.5:
        e = [min(e, key=lambda p: math.dist(p, c)) for c in q]
    r0, r1 = mix(e[0], e[3], .5), mix(e[1], e[2], .5)
    r0, r1 = mix(r0, r1, hip), mix(r1, r0, hip)
    A = lambda p, h: (p[0], h, p[1])
    ye = y - 0.05
    for a, b, s, t in ((e[0], e[1], r0, r1), (e[2], e[3], r1, r0)):
        face(key, [A(a, ye), A(b, ye), A(t, y + rise), A(s, y + rise)], UP)
    for a, b, s in ((e[1], e[2], r1), (e[3], e[0], r0)):
        k = key if hip > 0 else (gable or key)
        m = mix(a, b, .5)
        cx, cz = mix(r0, r1, .5)
        face(k, [A(a, ye), A(b, ye), A(s, y + rise)], (m[0] - cx, 0.4 if hip > 0 else 0.0, m[1] - cz))
    flat(key, e, ye - 0.02, False)


def box(key, x, z, y0, sx, sy, sz, ang=0.0, bottom=False):
    c, s = math.cos(ang), math.sin(ang)
    q = [(x + a * sx / 2 * c - b * sz / 2 * s, z + a * sx / 2 * s + b * sz / 2 * c) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    prism(key, q, y0, y0 + sy, bottom=bottom)


def tube(key, a, b, r0, r1=None, n=8, cap=False):
    r1 = r0 if r1 is None else r1
    d = sub(b, a); L = math.sqrt(dot(d, d)); d = (d[0] / L, d[1] / L, d[2] / L)
    x = cross(d, (0, 0, 1)) if abs(d[2]) < .9 else cross(d, (1, 0, 0))
    l = math.sqrt(dot(x, x)); x = (x[0] / l, x[1] / l, x[2] / l); y = cross(d, x)
    pt = lambda o, r, t: tuple(o[i] + (x[i] * math.cos(t) + y[i] * math.sin(t)) * r for i in range(3))
    for i in range(n):
        t0, t1 = math.tau * i / n, math.tau * (i + 1) / n
        tm = (t0 + t1) / 2
        h = tuple(x[k] * math.cos(tm) + y[k] * math.sin(tm) for k in range(3))
        face(key, [pt(a, r0, t0), pt(a, r0, t1), pt(b, r1, t1), pt(b, r1, t0)], h)
    if cap:
        face(key, [pt(b, r1, math.tau * i / n) for i in range(n)], d)


def blob(key, c, r, ry, n=7, m=4):
    """A slightly uneven ball of leaves: smooth, darker underneath."""
    def P(i, j):
        i %= n
        k = 1 + .16 * math.sin(i * 2.3 + j * 1.9 + c[0])
        d = (math.sin(math.pi * j / m) * math.cos(math.tau * i / n), math.cos(math.pi * j / m), math.sin(math.pi * j / m) * math.sin(math.tau * i / n))
        return (c[0] + r * k * d[0], c[1] + ry * k * d[1], c[2] + r * k * d[2]), d
    p = G.parts.setdefault(key if key[0] != "#" else K + "paint", ([], [], []))
    base = _hex(key) if key[0] == "#" else (0.0, 0.0, 0.0)
    for j in range(m):
        for i in range(n):
            q = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]
            for t in ((0, 1, 2), (0, 2, 3)):
                if (j == 0 and t == (0, 1, 2)) or (j == m - 1 and t == (0, 2, 3)):
                    continue
                v = [q[x] for x in t]
                nn = cross(sub(v[1][0], v[0][0]), sub(v[2][0], v[0][0]))
                if dot(nn, v[0][1]) + dot(nn, v[1][1]) + dot(nn, v[2][1]) < 0:
                    v = v[::-1]
                for pt, d in v:
                    f = .72 + .28 * (d[1] * .5 + .5) + .06 * math.sin(pt[0] * 7 + pt[2] * 5)
                    p[0].append(pt); p[1].append(d); p[2].append(tuple(min(1.0, x * f) for x in base))


def sign(text, w, u, y, o, h, col, wide=0.0):
    """Lettering (a Label3D in the game): centre u along wall w, y high, o out; h letter height, wide its widest."""
    if not G.far:
        p = w.P(u, y, o)
        G.signs.append([text, round(p[0], 3), round(y, 3), round(p[2], 3), round(w.n[0], 4), round(w.n[1], 4), h, col, wide])


# ---------------------------------------------------------------- glb
def write(path, nodes, origin=(0.0, 0.0)):
    """nodes: {name: parts}. One mesh per node, one primitive per material; colours are sRGB values."""
    js = dict(asset=dict(version="2.0", generator="lm_sv_chatham_front_kit"), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[],
              materials=[], accessors=[], bufferViews=[], buffers=[])
    blob_, mats = bytearray(), {}

    def acc(arr, typ, ct, norm=False, mm=False):
        while len(blob_) % 4:
            blob_.append(0)
        b = arr.tobytes()
        js["bufferViews"].append(dict(buffer=0, byteOffset=len(blob_), byteLength=len(b), target=34963 if typ == "SCALAR" else 34962))
        blob_.extend(b)
        a = dict(bufferView=len(js["bufferViews"]) - 1, componentType=ct, count=len(arr), type=typ)
        if norm: a["normalized"] = True
        if mm: a["min"] = [float(v) for v in arr.min(0)]; a["max"] = [float(v) for v in arr.max(0)]
        js["accessors"].append(a)
        return len(js["accessors"]) - 1

    for name, parts in nodes.items():
        prims = []
        for key in sorted(parts):
            v, n, c = parts[key]
            rows = np.concatenate([np.array(v, np.float32) - np.array([origin[0], 0, origin[1]], np.float32),
                                   np.array(n, np.float32), np.array(c, np.float32)], axis=1)
            rows = np.round(rows, 4).astype(np.float32)
            u, ix = np.unique(rows, axis=0, return_inverse=True)
            ix = ix.reshape(-1).astype(np.uint32)
            if key not in mats:
                mats[key] = len(js["materials"])
                js["materials"].append(dict(name=key, pbrMetallicRoughness=dict(baseColorFactor=[.7, .7, .7, 1], metallicFactor=0, roughnessFactor=.9)))
            at = dict(POSITION=acc(u[:, :3], "VEC3", 5126, mm=True), NORMAL=acc(u[:, 3:6], "VEC3", 5126))
            if key.startswith("lm_sv_chatham_front_"):
                col = np.ones((len(u), 4), np.uint8) * 255
                col[:, :3] = np.clip(np.round(u[:, 6:9] * 255), 0, 255)
                at["COLOR_0"] = acc(col, "VEC4", 5121, norm=True)
            prims.append(dict(attributes=at, indices=acc(ix, "SCALAR", 5125), material=mats[key]))
        js["meshes"].append(dict(name=name, primitives=prims))
        js["nodes"].append(dict(name=name, mesh=len(js["meshes"]) - 1))
        js["scenes"][0]["nodes"].append(len(js["nodes"]) - 1)
    while len(blob_) % 4:
        blob_.append(0)
    js["buffers"].append(dict(byteLength=len(blob_)))
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob_)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob_), 0x004E4942) + bytes(blob_))
