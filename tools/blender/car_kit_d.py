# Medway Drive car bodies, set d (estate, police, executive): what this set adds to car_common_d.py (a copy of
# car_common.py). CarD is car_common_d.Car with
#   - creased sides and bonnet (crease_rows: vertices on those rows keep one normal per side of the fold),
#     rounded corners in plan, a raked rear pillar;
#   - region(): cuts the panels along any outline seen from the front, rear, side or top, and either takes the
#     piece out (lamps, intakes, handles: hole()) or gives it another material (livery, lettering: colour());
#   - solid(): a block standing on, or down inside, the surface (lamp modules, grille bars, lips);
#   - loft(): smooth closed shapes (seats, mirrors, spoilers), ribbon(): strips along the body's own rows;
#   - a fuller cabin.
# All coordinates are the game's body space, as in car_common.
import math, os, tempfile
import numpy as np
import car_common_d as C
from car_common_d import Car, Part, _nrm, _sm, poly_at, WHITE, DARK, Curve1, row_kind

C.TMP = os.path.join(tempfile.gettempdir(), "md_car_d")     # four modellers run at once: own temporary folder
os.makedirs(C.TMP, exist_ok=True)

C.GAME["estate"] = dict(hw=0.9, wz=1.39, wr=0.325, len=4.68,
                        shell=[[2.3, 0.32], [2.36, 0.56], [2.2, 0.8], [1.05, 0.93], [-2.0, 0.99], [-2.33, 0.92], [-2.36, 0.34]],
                        glass=[[1.08, 0.92], [0.24, 1.39], [-2.02, 1.41], [-2.28, 0.99]],
                        roof=[[0.28, 1.38], [-2.0, 1.4], [-1.98, 1.47], [0.22, 1.45]])
C.GAME["police"] = C.GAME["estate"]
# proposed style (docs/CAR_BODIES_d.md): not in scripts/car_model.gd yet
C.GAME["executive"] = dict(hw=0.935, wz=1.48, wr=0.345, len=4.96,
                           shell=[[2.46, 0.31], [2.51, 0.55], [2.34, 0.8], [1.06, 0.94], [-1.86, 1.0], [-2.42, 0.95], [-2.47, 0.34]],
                           glass=[[1.09, 0.93], [0.17, 1.37], [-1.12, 1.38], [-1.98, 1.0]],
                           roof=[[0.22, 1.36], [-1.1, 1.37], [-1.06, 1.44], [0.14, 1.43]])

C.MAT.update({
    "police_white": ((0.86, 0.87, 0.88), 1, 0.05, 0.35, None),
    "police_blue": ((0.012, 0.075, 0.42), 1, 0.05, 0.35, None),
    "police_yellow": ((0.72, 0.88, 0.02), 1, 0.0, 0.4, None),
    "light_blue": ((0.01, 0.09, 0.75), 1, 0.0, 0.15, (0.03, 0.2, 1.0)),
    "lamp_clear": ((0.75, 0.77, 0.8), 1, 0.2, 0.15, None),
})
C.AO_MATS = ["paint", "police_white", "police_blue", "police_yellow"]
C.LODROWS = dict(C.LODROWS)
C.LODROWS[1] = ["c0", "f2", "s0", "s1", "s2", "s3", "s4", "sh", "g2", "k", "t1", "t2", "c1"]

LAMP = {"head": ("Lights_Head", "light_head"), "tail": ("Lights_Tail", "light_tail"),
        "ind": ("Lights_Indicator", "light_ind"), "rev": ("Lights_Reverse", "light_rev")}
VIEW = {"front": np.array([0, 0, -1.0]), "rear": np.array([0, 0, 1.0]), "top": np.array([0, -1.0, 0])}


def arc(cx, cy, r, n=8, squash=1.0):
    a = np.linspace(math.pi, 0, n + 1)
    return [(cx + r * math.cos(t), cy + r * squash * math.sin(t)) for t in a], [(cx + r * math.cos(t), cy - r * squash * math.sin(t)) for t in a]


def box2(cx, cy, w, h):
    return [(cx - w / 2, cy + h / 2), (cx + w / 2, cy + h / 2)], [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2)]


def clip2(poly, clip):
    """Convex polygon `poly` clipped to convex `clip` (2D)."""
    c = np.mean(np.array(clip), 0)
    out = [np.array(p, float) for p in poly]
    for i in range(len(clip)):
        a, b = np.array(clip[i], float), np.array(clip[(i + 1) % len(clip)], float)
        n = np.array([-(b - a)[1], (b - a)[0]])
        if np.dot(n, c - a) < 0:
            n = -n
        res = []
        for k in range(len(out)):
            p, q = out[k], out[(k + 1) % len(out)]
            dp, dq = np.dot(n, p - a), np.dot(n, q - a)
            if dp >= 0:
                res.append(p)
            if (dp > 0 > dq) or (dp < 0 < dq):
                res.append(p + (q - p) * dp / (dp - dq))
        out = res
        if len(out) < 3:
            return []
    return out


def loft(pt, rings, mat, cap=(True, True), closed=True, uv=WHITE, crease=0.35, inside=None):
    """Quads between successive rings of points with averaged normals (faces that differ by more than `crease`
    in cosine keep their own). inside: a point (or one per ring) the surface faces away from."""
    R = [np.array(r, float) for r in rings]
    nr, nk = len(R), len(R[0])
    kk = nk if closed else nk - 1
    cen = [np.mean(r, 0) for r in R] if inside is None else [np.array(inside, float)] * nr
    fn = {}
    for i in range(nr - 1):
        for k in range(kk):
            a, b, c, d = R[i][k], R[i + 1][k], R[i + 1][(k + 1) % nk], R[i][(k + 1) % nk]
            g = np.cross(c - a, d - b)
            if np.dot(g, (a + b + c + d) * 0.25 - (cen[i] + cen[i + 1]) * 0.5) < 0:
                g = -g
            fn[i, k] = g
    for (i, k), g in fn.items():
        gn = _nrm(g)
        ids = []
        for vi, vk in ((i, k), (i + 1, k), (i + 1, (k + 1) % nk), (i, (k + 1) % nk)):
            acc = np.zeros(3)
            for a in (vi - 1, vi):
                for b in (vk - 1, vk):
                    f = fn.get((a, b % nk if closed else b))
                    if f is not None and np.dot(_nrm(f), gn) > crease:
                        acc += f
            ids.append(pt.vert(R[vi][vk], _nrm(acc) if np.linalg.norm(acc) > 1e-12 else gn, uv))
        if np.linalg.norm(g) > 1e-12:
            pt.face(ids, mat, g)
    for on, i, o in ((cap[0], 0, 1), (cap[1], nr - 1, nr - 2)):
        if on:
            c = np.mean(R[i], 0)
            ref = c - np.mean(R[o], 0)
            for k in range(kk):
                pt.flat([c, R[i][k], R[i][(k + 1) % nk]], mat, ref, uv)


def rrect(w, h, r, n=2):
    """Rounded rectangle outline (2D), counter-clockwise, 4 * (n + 1) points."""
    out = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


# ------------------------------------------------------------------------------------------------ lettering
def letter(ch, w=0.64, s=0.21, c=0.2):
    """A plain block letter as convex quads in a cell w wide, 1 high."""
    def R(x0, y0, x1, y1):
        return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

    def octo(x0, y0, x1, y1, c):
        return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]
    if ch == "I":
        return s, [R(0, 0, s, 1)]
    if ch == "L":
        return w * 0.9, [R(0, 0, s, 1), R(s, 0, w * 0.9, s * 0.9)]
    if ch == "E":
        t = s * 0.88
        return w * 0.92, [R(0, 0, s, 1), R(s, 0, w * 0.92, t), R(s, 0.5 - t / 2, w * 0.85, 0.5 + t / 2), R(s, 1 - t, w * 0.92, 1)]
    if ch in "OC":
        o, i = octo(0, 0, w, 1, c), octo(s, s * 0.88, w - s, 1 - s * 0.88, c * 0.45)
        q = [[o[k], o[(k + 1) % 8], i[(k + 1) % 8], i[k]] for k in range(8)]
        if ch == "C":
            q[2:3] = [[(w, c), (w, 0.34), (w - s, 0.34), i[2]], [(w, 1 - c), (w, 0.66), (w - s, 0.66), i[3]]]
        return w, q
    if ch == "P":
        y0 = 0.4
        o, i = octo(-c, y0, w, 1, c), octo(s - c * 0.45, y0 + s * 0.85, w - s, 1 - s * 0.85, c * 0.45)
        o[0] = (s, y0)
        o[5] = (s, 1)
        i[0] = (s, i[0][1])
        i[5] = (s, i[5][1])
        return w, [R(0, 0, s, 1)] + [[o[k], o[k + 1], i[k + 1], i[k]] for k in range(5)]
    raise ValueError(ch)


def word(text, height, gap=0.14):
    """[(convex quad in metres from the lower left corner)], total width."""
    x, out = 0.0, []
    for ch in text:
        w, q = letter(ch)
        out += [[(x + a, b) for a, b in poly] for poly in q]
        x += w + gap
    return [[(a * height, b * height) for a, b in p] for p in out], (x - gap) * height


class CarD(Car):
    def __init__(s, spec, lod=0):
        s.crease = set(spec.get("crease_rows", ()))
        s.lean = Curve1(spec["lean"], 0.12) if spec.get("lean") else None
        s.sidep = [Curve1(v, 0.25) for v in spec["side"]]
        s.liney = Curve1(spec["line_y"], 0.5)
        super().__init__(spec, lod)

    # ---- shape
    def hwz(s, z):
        w = super().hwz(z)
        z = np.asarray(z, float)
        rf, dz = s.sp["corner_f"]
        t = np.clip((z - (s.zN - dz)) / dz, 0, 1)
        w = w - rf * (1 - np.sqrt(np.maximum(1 - t * t, 0)))
        rr, dz = s.sp["corner_r"]
        t = np.clip(((s.zT + dz) - z) / dz, 0, 1)
        return w - rr * (1 - np.sqrt(np.maximum(1 - t * t, 0)))

    def arch_near(s, zs, reach=0.10):
        out = np.zeros(len(zs))
        for a in s.axles:
            out = np.maximum(out, _sm(1 - (np.abs(zs - a) - s.ra) / reach))
        return out

    def rings(s, zs):
        P = super().rings(zs)
        sp, zs = s.sp, np.asarray(zs, float)
        lo, hi, H, hs, ay, ina, ys = s._base(zs)
        hw = s.hwz(zs)
        ix = s.ALL.index
        y2 = np.minimum(np.full(len(zs), sp["mid_y"]), lo + 0.6 * (ys - lo))
        f, r = zs > s.zf_b - 1e-6, zs < s.zr_b + 1e-6
        y2[f] = np.clip(sp["bump_f"], lo[f] + 0.3 * (ys[f] - lo[f]), lo[f] + 0.88 * (ys[f] - lo[f]))
        y2[r] = np.clip(sp["bump_r"], lo[r] + 0.3 * (ys[r] - lo[r]), lo[r] + 0.88 * (ys[r] - lo[r]))
        yc = np.clip(s.liney(zs), y2 + 0.25 * (ys - y2), y2 + 0.86 * (ys - y2))
        Y = [lo + (y2 - lo) * 0.10, lo + (y2 - lo) * 0.42, y2, y2 + (yc - y2) * 0.5, yc]
        rise = [0.0, 0.018, 0.036, 0.056, 0.08]
        hs2 = np.clip(H / 0.15, 0, 1)
        near = s.arch_near(zs)
        for i in range(5):
            Y[i] = np.where(ina, np.maximum(Y[i], ay + rise[i]), Y[i])
            Y[i] = np.minimum(Y[i], ys - (5 - i) * 0.006 * hs2)
            Y[i] = np.maximum(Y[i], lo + (i + 1) * 1e-4)
            j = ix("s%d" % i)
            P[:, j, 1] = Y[i]
            # at the corners of the nose and tail the side runs up into the shoulder without a ledge
            end = np.maximum(_sm((zs - s.zN + 0.19) / 0.15), _sm((s.zT + 0.19 - zs) / 0.15))
            ins = s.sidep[i](zs) * (1 - end) + (sp["ins"][5] + 0.002 * (4 - i)) * end
            P[:, j, 0] = np.minimum(hw - ins + sp["flare"] * near * [1, 1, 0.8, 0.3, 0][i], hw)
        if s.lean is not None:
            ln = s.lean(zs)
            ks, kk = ix("sh"), ix("k")
            dy = np.maximum(P[:, kk, 1] - P[:, ks, 1], 1e-4)
            for t in ("g1", "g2"):
                P[:, ix(t), 2] += ln * (P[:, ix(t), 1] - P[:, ks, 1]) / dy
            for j in range(kk, P.shape[1]):
                P[:, j, 2] += ln * np.clip(P[:, j, 0] / np.maximum(P[:, kk, 0], 1e-3), 0, 1) ** 3
        if sp.get("top_dy"):
            for j in range(ix("t1"), P.shape[1]):
                P[:, j, 1] += sp["top_dy"](s, s.ALL[j], zs)
        return P

    def vnorm(s, i, j, q):
        if q is None or s.rows[j] not in s.crease or not s.zT + 0.17 < s.zs[i] < s.zN - 0.17:
            return super().vnorm(i, j, q)
        acc = np.zeros(3)
        nz = s.P.shape[0]
        for a in (i - 1, i):
            if 0 <= a < nz - 1:
                acc += s.QN[a, q[1]]
        if abs(s.P[i, j, 0]) < 1e-9:
            acc[0] = 0
        L = np.linalg.norm(acc)
        return acc / L if L > 1e-9 else s.N[i, j]

    def build_shell(s):
        super().build_shell()
        if s.lod == 2:
            s.wells()

    # ---- cutting
    @staticmethod
    def flat2(view, p):
        return (p[2], p[1]) if view == "side" else ((p[0], p[2]) if view == "top" else (p[0], p[1]))

    def region(s, nodes, view, poly, mats=("paint",), to=None, sx=1, ok=None):
        """Cut the faces of `nodes` along the convex outline `poly` as seen in `view` (side: from side sx). The
        inside takes material `to`, or is taken out (to=None). -> the inside pieces [(node, [(p, n, uv)])]."""
        V = np.array([-sx, 0, 0.0]) if view == "side" else VIEW[view]
        Q = np.array(poly, float)
        A = 0.5 * np.sum(Q[:, 0] * np.roll(Q[:, 1], -1) - np.roll(Q[:, 0], -1) * Q[:, 1])
        if abs(A) < 1e-9:
            return []
        if A < 0:
            Q = Q[::-1]
        lo, hi = Q.min(0), Q.max(0)
        E = []
        for i in range(len(Q)):
            a, b = Q[i], Q[(i + 1) % len(Q)]
            d = b - a
            L = np.linalg.norm(d)
            if L > 1e-7:
                E.append((a, np.array([-d[1], d[0]]) / L))
        got = []
        for node in nodes:
            pt = s.parts.get(node)
            if pt is None:
                continue
            F, M = [], []
            for f, m in zip(pt.f, pt.m):
                if m not in mats:
                    F.append(f); M.append(m)
                    continue
                ps = [pt.v[i] for i in f]
                q2 = np.array([s.flat2(view, p) for p in ps])
                if (q2.max(0) <= lo + 1e-7).any() or (q2.min(0) >= hi - 1e-7).any():
                    F.append(f); M.append(m)
                    continue
                c = np.mean(ps, 0)
                far = {"front": c[2] < 1.2, "rear": c[2] > -1.2, "side": c[0] * sx < 0.35, "top": c[1] < 0.6}[view]
                g = np.zeros(3)
                for k in range(1, len(ps) - 1):
                    g = g + np.cross(ps[k] - ps[0], ps[k + 1] - ps[0])
                L = np.linalg.norm(g)
                if far or L < 1e-12 or np.dot(g, V) > -(0.45 if view == "side" and s.lod else 0.06) * L or (ok and not ok(c)):
                    F.append(f); M.append(m)
                    continue
                rem = [(pt.v[i], pt.n[i], pt.uv[i]) for i in f]
                outs = []
                for a, n in E:
                    d = [float(np.dot(np.array(s.flat2(view, v[0])) - a, n)) for v in rem]
                    if min(d) >= -1e-6:
                        continue
                    if max(d) <= 1e-6:
                        rem = []
                        break
                    pin, pout = [], []
                    for k in range(len(rem)):
                        v0, v1, d0, d1 = rem[k], rem[(k + 1) % len(rem)], d[k], d[(k + 1) % len(rem)]
                        if d0 >= -1e-6:
                            pin.append(v0)
                        if d0 <= 1e-6:
                            pout.append(v0)
                        if (d0 > 1e-6 and d1 < -1e-6) or (d0 < -1e-6 and d1 > 1e-6):
                            t = d0 / (d0 - d1)
                            nv = (v0[0] + (v1[0] - v0[0]) * t, _nrm(v0[1] + (v1[1] - v0[1]) * t),
                                  tuple(np.array(v0[2]) + (np.array(v1[2]) - np.array(v0[2])) * t))
                            pin.append(nv)
                            pout.append(nv)
                    if len(pout) >= 3:
                        outs.append(pout)
                    rem = pin
                    if len(rem) < 3:
                        rem = []
                        break
                if not rem:
                    F.append(f); M.append(m)
                    continue
                for o in outs:
                    F.append(tuple(pt.vert(*v) for v in o)); M.append(m)
                got.append((node, rem))
                if to:
                    F.append(tuple(pt.vert(*v) for v in rem)); M.append(to)
            pt.f, pt.m = F, M
        return got

    @staticmethod
    def strips(top, bot):
        return [[top[i], top[i + 1], bot[i + 1], bot[i]] for i in range(len(top) - 1)]

    @staticmethod
    def whole(top, bot):
        """The outline as one polygon if it is (nearly) convex, else as strips."""
        P = np.array(list(top) + list(bot)[::-1], float)
        d = np.roll(P, -1, 0) - P
        e = np.roll(d, -1, 0)
        cr = d[:, 0] * e[:, 1] - d[:, 1] * e[:, 0]
        return [list(map(tuple, P))] if (cr < 1e-4).all() else CarD.strips(top, bot)

    def hole(s, node, view, top, bot, depth, nodes=("Body",), wall="trim_black", lip=0.0, lipmat="paint", floor="trim_black",
             both=True, sx=1, n=6, m=1, mats=None, flush=False, layer=0):
        """A recess: the panels are cut along the outline (top and bot: polylines with the same number of
        points), walls go down `depth` along the view and a floor closes it. lip: that much of the wall is
        painted and leans in a little (a rolled edge). LOD1 / LOD2: a dark patch laid on the panel instead."""
        mats = mats or ("paint", s.sp["bumper_mat"])
        if s.lod == 2 and (top[-1][0] - top[0][0]) * (top[0][1] - bot[0][1]) < 0.016:
            return
        if s.lod > 0:      # far models: a patch laid on the panel (LOD2 drops the small ones)
            w = np.ptp([p[0] for p in list(top) + list(bot)])
            nl = int(math.ceil(w / (0.21 if s.lod == 1 else 0.42)))
            nl += nl % 2 if not both else 0     # a point on the centre line, where a bowed nose stands out most
            s.solid("Body", floor, view, top, bot, both=both, sx=sx, layer=0, m=2 if top[0][1] - bot[0][1] > 0.12 else 1, nl=nl)
            return
        for sd in ((1, -1) if both else (sx,)):
            V = np.array([-sd, 0, 0.0]) if view == "side" else VIEW[view]
            mx = sd if (both and view != "side") else 1
            T, B = [(a * mx, b) for a, b in top], [(a * mx, b) for a, b in bot]
            loop = [np.array(p, float) for p in T + B[::-1]]
            cen = np.mean(loop, 0)
            got = []
            for q in s.strips(T, B):
                got += s.region(nodes, view, q, mats, None, sd)

            def on_edge(p):
                for a, b in zip(loop, loop[1:] + loop[:1]):
                    d = b - a
                    L2 = d @ d
                    if L2 < 1e-12:
                        continue
                    t = min(1, max(0, (p - a) @ d / L2))
                    if np.linalg.norm(a + d * t - p) < 2e-5:
                        return True
                return False
            pt = s.part(node)
            for _, pc in got:
                for k in range(len(pc)):
                    a, b = pc[k], pc[(k + 1) % len(pc)]
                    a2, b2 = np.array(s.flat2(view, a[0])), np.array(s.flat2(view, b[0]))
                    if np.linalg.norm(a[0] - b[0]) < 1e-5 or not on_edge((a2 + b2) / 2) or not on_edge(a2 * 0.8 + b2 * 0.2):
                        continue
                    c3 = {"side": lambda c: np.array([a[0][0], c[1], c[0]]), "top": lambda c: np.array([c[0], a[0][1], c[1]])}.get(
                        view, lambda c: np.array([c[0], c[1], a[0][2]]))(cen)
                    pa, pb = a[0], b[0]
                    if lip > 0:
                        inn = lambda p: p + V * lip + _nrm(c3 - p) * lip * 0.45
                        qa, qb = inn(pa), inn(pb)
                        ref = _nrm(c3 - (pa + pb) / 2) - V * 0.6
                        w = _nrm(np.cross(qb - pa, qa - pb))
                        w = w if np.dot(w, ref) > 0 else -w
                        ids = [pt.vert(pa, _nrm(a[1] + w), a[2]), pt.vert(pb, _nrm(b[1] + w), b[2]), pt.vert(qb, w, b[2]), pt.vert(qa, w, a[2])]
                        pt.face(ids, lipmat, ref)
                        pa, pb = qa, qb
                    pt.flat([pa, pb, pb + V * depth, pa + V * depth], wall, c3 - (pa + pb) / 2)
        s.solid(node, floor, view, top, bot, n=n, m=m, d0=depth + lip - 0.001, both=both, sx=sx)

    def colour(s, nodes, view, polys, to, mats=("paint",), sx=1, ok=None):
        for q in polys:
            s.region(nodes, view, q, mats, to, sx, ok)

    # ---- blocks on or in the surface
    def solid(s, node, mat, view, top, bot, n=4, m=1, d0=-0.004, d1=None, both=True, sx=1, side=None, cell=None, layer=1,
              uv=WHITE, taper=0.0, keep=False, nl=None):
        """A block whose face follows the body at depth d0 (along the view, + inwards) with sides back to depth
        d1. taper: the face is that fraction smaller than the foot. keep: a node of its own on every LOD."""
        if s.lod > 0:
            n, m = nl or (max(1, (n + 1) // 2) if s.lod == 1 else (2 if n > 5 or (not both and n > 3) else 1)), m if nl else 1
            d0 = min(d0, -(0.014 + 0.006 * layer) * (1.0 if s.lod == 1 else 2.0))
            d1 = None
        for sd in ((1, -1) if both else (sx,)):
            V = np.array([-sd, 0, 0.0]) if view == "side" else VIEW[view]
            mx = sd if view != "side" and both else 1
            G, N3, last = {}, {}, None
            for iu in range(n + 1):
                a, b = poly_at(top, iu / n), poly_at(bot, iu / n)
                for iv in range(m + 1):
                    q = a + (b - a) * iv / m
                    hit = s.proj(view, q[0] * mx, q[1], sd) or last
                    if hit is None:
                        continue
                    last = hit
                    G[iu, iv] = hit[0]
                    N3[iu, iv] = _nrm(hit[1] - V * 0.8)
            if len(G) < (n + 1) * (m + 1):
                continue
            cen = np.mean(list(G.values()), 0)
            face = {k: p + (cen - p) * taper + V * d0 for k, p in G.items()}
            for iu in range(n):
                for iv in range(m):
                    nd, mt = cell((iu + 0.5) / n, (iv + 0.5) / m) if cell else (node, mat)
                    pt = s.part(nd) if not keep else s.own(nd)
                    ks = [(iu, iv), (iu + 1, iv), (iu + 1, iv + 1), (iu, iv + 1)]
                    pt.face([pt.vert(face[k], N3[k], uv) for k in ks], mt, -V)
            if d1 is not None:
                pt = s.part(node) if not keep else s.own(node)
                loop = [(i, 0) for i in range(n + 1)] + [(n, j) for j in range(1, m + 1)] + [(i, m) for i in range(n - 1, -1, -1)] + \
                       [(0, j) for j in range(m - 1, 0, -1)]
                for a, b in zip(loop, loop[1:] + loop[:1]):
                    pt.flat([face[a], face[b], G[b] + V * d1, G[a] + V * d1], side or mat, (face[a] + face[b]) / 2 - np.mean(list(face.values()), 0), uv)

    def own(s, node):
        """A part that keeps its own node on LOD1 and LOD2 (the police beacons)."""
        if node not in s.parts:
            s.parts[node] = Part()
        return s.parts[node]

    def lamp(s, kind, view, top, bot, floor, height=0.02, n=3, m=1, rim="chrome", **kw):
        """One lamp unit standing `height` proud of a recess floor at depth `floor`: a bright foot and the lens."""
        node, mat = LAMP[kind]
        if s.lod == 2 and kind in ("ind", "rev"):
            return
        s.solid(node, mat, view, top, bot, n=n, m=m, d0=floor - height, d1=floor, side=rim if s.lod == 0 else None, taper=0.06, **kw)

    def ribbon(s, mat, ra, ta, rb, tb, z0, z1, off=0.004, step=None, node=None):
        """A thin raised strip along the body between two places in the ring: (row, fraction to the next row)."""
        if s.lod > 1:
            return
        step = step or s.sp.get("strip_step", 0.16)
        cuts = sorted({z0, z1} | {v for d in s.doors if d["lr"] > 0 for v in (d["z0"] - 0.003, d["z0"] + 0.003, d["z1"] - 0.003, d["z1"] + 0.003) if z0 < v < z1})
        for a, b in zip(cuts[:-1], cuts[1:]):
            if b - a < 0.02:
                continue
            zz = np.linspace(a, b, max(2, int((b - a) / (step * (1 if s.lod == 0 else 3))) + 2))
            P = s.rings(zz)
            at = lambda r, t: P[:, s.ALL.index(r)] * (1 - t) + P[:, s.ALL.index(r) + 1] * t
            A, B = at(ra, ta), at(rb, tb)
            for sx in (1, -1):
                m = np.array([sx, 1, 1.0])
                d = s.door_at((a + b) / 2, sx)
                pt = s.part(node or (d["node"] if d else "Body"))
                for i in range(len(zz) - 1):
                    q = [A[i] * m, A[i + 1] * m, B[i + 1] * m, B[i] * m]
                    g = _nrm(np.cross(q[2] - q[0], q[3] - q[1]))
                    g = g if g[0] * sx + g[1] * 0.3 > 0 else -g
                    o = [p + g * off for p in q]
                    pt.flat(o, mat, g)
                    if s.lod == 0:
                        pt.flat([o[0], o[1], q[1], q[0]], mat, q[0] - q[3])
                        pt.flat([o[2], o[3], q[3], q[2]], mat, q[3] - q[0])

    # ---- fittings
    def mirrors2(s, mat="paint", size=(0.20, 0.115, 0.09), cap=None, y_up=0.06, ind=True):
        if s.lod == 2:
            return
        for d in s.doors[:2]:
            sx = 1 if d["lr"] > 0 else -1
            z = d["z1"] - s.sp["sail"] * 0.6
            hit = s.proj("side", z, s.ys_at(z) + y_up, sx)
            if hit is None:
                continue
            p, pt = hit[0], s.part(d["node"])
            w, h, dp = size
            c0 = p + np.array([sx * 0.075, 0.03, -0.02])
            if s.lod == 1:
                pt.box(c0 + np.array([sx * w / 2, 0, 0]), (w, h, dp), mat)
                continue
            loft(pt, [[p + np.array([-sx * 0.01, dy, dz]) for dy, dz in rrect(0.05, 0.08, 0.012, 1)],
                      [c0 + np.array([sx * 0.05, dy - 0.03, dz]) for dy, dz in rrect(0.03, 0.05, 0.01, 1)]], "trim_black", cap=(False, True))
            rings, faces = [], []
            for t, sc, zz in ((0.0, 0.62, 0.0), (0.06, 0.86, 0.0), (0.3, 1.0, 0.0), (0.7, 0.97, -0.008), (0.93, 0.8, -0.02), (1.0, 0.55, -0.028)):
                r = []
                for k in range(12):     # front half round, back flat
                    a = 2 * math.pi * k / 12
                    y, f = math.sin(a), math.cos(a)
                    y = math.copysign(abs(y) ** 0.7, y)
                    f = f if f > 0 else -0.25 * abs(f) ** 0.3
                    r.append(c0 + np.array([sx * w * t, y * h / 2 * sc, f * dp * 0.75 * sc + zz]))
                rings.append(r)
            loft(pt, rings, mat, crease=0.2)
            zb = -0.25 * dp * 0.75 - 0.012
            pt.flat([c0 + np.array([sx * w * t, y * h * 0.5, zb - 0.003 * (t > .5)]) for t, y in ((0.12, -0.76), (0.88, -0.66), (0.88, 0.66), (0.12, 0.76))], "chrome", (0, 0, -1))
            if ind:
                q = [c0 + np.array([sx * w * t, y * h, dp * f]) for t, y, f in ((0.45, -0.02, 0.765), (0.92, -0.02, 0.60), (0.92, 0.07, 0.60), (0.45, 0.07, 0.765))]
                s.part(d["node"]).flat(q, "light_ind", (sx * 0.3, 0, 1))

    def handles2(s, mat="paint", dy=-0.075, w=0.19):
        if s.lod != 0:
            return
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            z = d["z0"] + (0.16 if not d["rear"] else 0.15)
            y = s.liney(z) + dy if s.sp.get("handle_line") else s.ys_at(z) + dy
            t, b = arc(z, y, 0.062, 6, 0.42)
            s.hole(d["node"], "side", t, b, 0.022, nodes=(d["node"],), both=False, sx=sx, wall=mat, floor=mat, n=3)
            hit = s.proj("side", z, y, sx)
            c = hit[0] + np.array([sx * 0.010, 0.004, 0.006])
            loft(s.part(d["node"]), [[c + np.array([sx * dx * k, dy_ * k, u * w / 2]) + np.array([-sx * 0.012 * abs(u) ** 3, 0, 0]) for dx, dy_ in rrect(0.018, 0.026, 0.006, 1)]
                                     for u, k in ((-1, 0.7), (-0.8, 1), (0, 1.05), (0.8, 1), (1, 0.7))], mat)

    def rails(s, z0, z1, mat="trim_black", h=0.032, n=9):
        if s.lod == 2:
            return
        n = s.sp.get("rail_n", n) if s.lod == 0 else 4
        zz = np.linspace(z0, z1, n)
        P = s.rings(zz)[:, s.ALL.index("t1")]
        for sx in (1, -1):
            m = np.array([sx, 1, 1.0])
            rg = []
            for i in range(n):
                e = 0.0 if i in (0, n - 1) else 1.0
                c = P[i] * m + np.array([-sx * 0.012, h * e + 0.004, 0])
                rg.append([c + np.array([a, b, 0]) for a, b in rrect(0.028, 0.026, 0.007, 1)] if s.lod == 0 else [c + np.array([a, b, 0]) for a, b in ((-.014, -.013), (.014, -.013), (.014, .013), (-.014, .013))])
            loft(s.part("Body"), rg, mat)
            if s.lod == 0:
                for i in (n // 3, n - 1 - n // 3):
                    s.part("Body").box(P[i] * m + np.array([-sx * 0.012, h * 0.4, 0]), (0.02, h, 0.07), mat)

    def fin(s, z, mat="paint"):
        if s.lod != 0:
            return
        y = float(s.hi(z))
        loft(s.part("Body"), [[(a * w, y - 0.008 + h, z + b) for a, b in ((0, l), (0.7, l * 0.4), (1, -l * 0.3), (0.6, -0.055), (-0.6, -0.055), (-1, -l * 0.3), (-0.7, l * 0.4))]
                              for w, h, l in ((0.024, 0, 0.10), (0.018, 0.022, 0.05), (0.009, 0.045, 0.0), (0.004, 0.055, -0.03))], mat)

    def lipwing(s, node, z0, hw, chord, drop, thick=0.022, mat="paint", rise=0.0, tz=None):
        """A lip or roof spoiler: a tapered blade that leaves the surface at z0 and runs back `chord`."""
        if s.lod == 2:
            return
        xs = np.linspace(-hw, hw, 9 if s.lod == 0 else 4)
        rg = []
        for x in xs:
            hit = s.proj("top", x, z0)
            if hit is None:
                return
            p = hit[0]
            e = 1 - 0.35 * abs(x / hw) ** 4
            zb = -0.05 * (abs(x / hw) ** 2) * -1
            rg.append([p + np.array([0, 0.002, 0.03]), p + np.array([0, 0.006 + rise * 0.6, -chord * 0.5 * e]),
                       p + np.array([0, rise - drop, -chord * e + zb]), p + np.array([0, rise - drop - thick, -chord * e + zb + 0.004]),
                       p + np.array([0, -0.03 - drop * 0.3, -chord * 0.35 * e])])
        loft(s.part(node), rg, mat, crease=0.8)

    def exhaust2(s, pipes, y, w=0.05, h=0.05, depth=0.1, inset=0.012):
        """Tailpipe trims at x positions `pipes` (both signs listed); rounded, dark inside. The marker goes to
        the driver's side one."""
        if s.lod == 2:
            return
        pt = s.part("Exhaust")
        s.tip = None
        for x in pipes:
            hit = s.proj("rear", x, y)
            zt = hit[0][2] + inset if hit else -s.g.len / 2 + 0.05
            if s.tip is None or x < s.tip[0]:
                s.tip = np.array([x, y, zt])
            n = 2 if s.lod == 0 else 0
            sec = lambda k: rrect(w * k, h * k, min(w, h) * 0.45 * k, max(n, 1))
            rg = [[(x + a, y + b, zt + dz) for a, b in sec(k)] for dz, k in ((depth, 0.92), (0.0, 1.0))]
            loft(pt, rg, "chrome", cap=(False, s.lod > 0))
            if s.lod == 0:
                loft(pt, [[(x + a, y + b, zt) for a, b in sec(1.0)], [(x + a, y + b, zt) for a, b in sec(0.86)]], "chrome", cap=(False, False), inside=(x, y, zt + 1))
                inner = [[(x + a, y + b, zt + dz) for a, b in sec(k)] for dz, k in ((0.0, 0.86), (0.07, 0.8))]
                R = [np.array(r) for r in inner]
                for k in range(len(R[0])):
                    k2 = (k + 1) % len(R[0])
                    pt.flat([R[0][k], R[0][k2], R[1][k2], R[1][k]], "trim_black", np.array([x, y, zt]) - (R[0][k] + R[1][k2]) / 2)
                    pt.flat([np.array([x, y, zt + 0.07]), R[1][k], R[1][k2]], "trim_black", (0, 0, -1))

    # ---- cabin
    def cabin(s, fabric="interior", trim="trim_black", kit=False, screen=True, bright="chrome"):
        if s.lod != 0:
            return
        g, z, sp = s.g, s.zones, s.sp
        pt, M, K = s.part("Interior"), "interior", trim
        hip, hipr = g.seat(-1.0), g.seat(-1.0, True)
        fl = max(float(s.lo(0.0)) + 0.035, min(g.sill_y + 0.08, hip[1] - 0.15))
        zf, zr = z["cowl"] - 0.02, hipr[2] - 0.40
        wf, wr_ = float(s.hwz(zf)) - 0.07, float(s.hwz(zr)) - 0.07
        ybf, ybr = s.ys_at(zf) - 0.03, s.ys_at(zr) - 0.03
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wr_, fl, zr), (-wr_, fl, zr)], M, (0, 1, 0))
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wf, ybf, zf), (-wf, ybf, zf)], M, (0, 0, -1))
        pt.flat([(-wr_, fl, zr), (wr_, fl, zr), (wr_, ybr, zr), (-wr_, ybr, zr)], M, (0, 0, 1))
        zsh = z["rb"] + 0.03
        for sx in (1, -1):      # the sides behind the seats, and the inside of the tailgate
            xa, xb = sx * (float(s.hwz(zr)) - 0.075), sx * (float(s.hwz(zsh)) - 0.09)
            pt.flat([(xa, fl, zr), (xb, fl, zsh), (xb, s.ys_at(zsh) - 0.012, zsh), (xa, s.ys_at(zr) - 0.012, zr)], M, (-sx, 0, 0))
        if sp["boot_glass"]:
            yt = float(s.hi(z["rb"] + 0.02)) - 0.02
            for x0, x1 in ((-0.66, 0.0), (0.0, 0.66)):
                s.part("Boot").flat([(x0, 0.62, z["rb"] + 0.015), (x1, 0.62, z["rb"] + 0.015), (x1, yt, z["rb"] + 0.035), (x0, yt, z["rb"] + 0.035)], M, (0, 0, 1))
        ws = float(s.hwz(zsh)) - 0.14
        pt.flat([(-wr_, ybr, zr), (wr_, ybr, zr), (ws, s.ys_at(zsh) - 0.05, zsh), (-ws, s.ys_at(zsh) - 0.05, zsh)], M, (0, 1, 0))
        spans, cur = [], zf
        for d in sorted([d for d in s.doors if d["lr"] > 0], key=lambda d: -d["z1"]):
            if cur - d["z1"] > 0.02:
                spans.append((cur, d["z1"]))
            cur = d["z0"]
        if cur - zr > 0.02:
            spans.append((cur, zr))
        for a, b in spans:
            for sx in (1, -1):
                xa, xb = sx * (float(s.hwz(a)) - 0.07), sx * (float(s.hwz(b)) - 0.07)
                pt.flat([(xa, fl, a), (xb, fl, b), (xb, s.ys_at(b) - 0.03, b), (xa, s.ys_at(a) - 0.03, a)], M, (-sx, 0, 0))
        # inner sills under the doors
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            a, b = d["z1"], d["z0"]
            xa, xb = float(s.hwz(a)) - 0.07, float(s.hwz(b)) - 0.07
            ya, yb = (float(s.rings(np.array([q]))[0, s.ALL.index("s1"), 1]) for q in (a - 0.01, max(b + 0.01, b + 0.01)))
            pt.flat([(sx * xa, fl, a), (sx * xb, fl, b), (sx * xb, yb, b), (sx * xa, ya, a)], M, (-sx, 0, 0))
            pt.flat([(sx * xa, ya, a), (sx * xb, yb, b), (sx * (xb + 0.05), yb, b), (sx * (xa + 0.05), ya, a)], K, (0, 1, 0))
        # dashboard: one moulding right across, deeper in front of the driver
        xw = -abs(hip[0])
        prof = lambda x: [(0.0, 0.01), (-0.10, 0.03), (-0.20, 0.02), (-0.27, -0.015), (-0.29, -0.06), (-0.255, -0.12), (-0.30, -0.20), (-0.25, -0.30), (-0.05, -0.32)]
        yd = ybf
        rg = []
        for x in np.linspace(-(wf - 0.01), wf - 0.01, 9):
            e = 1 - 0.12 * abs(x / wf) ** 3
            rg.append([(x, yd + b, zf + a * e) for a, b in prof(x)])
        loft(pt, rg, K, crease=0.55, inside=(0, yd - 0.12, zf - 0.12))
        # instrument hood, centre screen, vents, console, selector
        hood = [[(xw + a * k, yd + 0.012 + b * k2, zf - q) for a, b in ((-0.17, 0), (-0.15, 0.055), (-0.07, 0.075), (0.07, 0.075), (0.15, 0.055), (0.17, 0))] for q, k, k2 in ((0.05, 0.9, 0.5), (0.17, 1.0, 0.95), (0.285, 1.0, 1.0))]
        loft(pt, hood, K, cap=(False, False), closed=False, crease=0.5, inside=(xw, yd - 0.1, zf - 0.2))
        pt.flat([(xw - 0.155, yd - 0.02, zf - 0.262), (xw + 0.155, yd - 0.02, zf - 0.262), (xw + 0.13, yd + 0.068, zf - 0.245), (xw - 0.13, yd + 0.068, zf - 0.245)], "display", (0, 0.1, -1))
        if screen:
            pt.obox((0.0, yd + 0.055, zf - 0.262), ((1, 0, 0), (0, 0.985, 0.17), (0, -0.17, 0.985)), (0.27, 0.155, 0.014), K, mats={(2, -1): "display"})
        for x in (-(wf - 0.1), 0.0 - 0.09, 0.09, wf - 0.1):
            pt.box((x, yd - 0.045, zf - 0.293), (0.13, 0.045, 0.012), "trim_black", mats={(2, -1): "rubber"})
        pt.box((0.0, yd - 0.077, zf - 0.292), (2 * wf - 0.12, 0.007, 0.01), bright)
        zc0, zc1 = zf - 0.24, hip[2] - 0.16
        yc = hip[1] - 0.02
        loft(pt, [[(x, y + (0.10 if zq > zc0 - 0.05 else 0), zq) for x, y in ((-0.12, fl), (-0.115, yc - 0.02), (-0.095, yc), (0.095, yc), (0.115, yc - 0.02), (0.12, fl))] for zq in (zc0, zc0 - 0.12, zc1 + 0.28)], K, closed=False, inside=(0, fl, zc0 - 0.3), crease=0.6, cap=(False, False))
        pt.box((0, (fl + yc + 0.09) / 2, zc1 + 0.13), (0.21, yc + 0.09 - fl, 0.32), fabric, skip=((1, -1),))
        pt.cyl((0, yc, zc0 - 0.25), (0, yc + 0.07, zc0 - 0.265), 0.012, 6, "chrome")
        pt.blob((0, yc + 0.085, zc0 - 0.27), (0.024, 0.03, 0.028), K, 6, 4)
        if kit:     # the police car's data terminal and handset
            pt.obox((0.17, yd + 0.02, zf - 0.36), ((1, 0, 0), (0, 0.94, 0.34), (0, -0.34, 0.94)), (0.26, 0.17, 0.03), K, mats={(2, -1): "display"})
            pt.beam((0.17, yd - 0.05, zf - 0.35), (0.12, yd - 0.22, zf - 0.27), 0.03, 0.03, K)
            pt.box((-0.075, yc + 0.045, zc0 - 0.12), (0.05, 0.09, 0.05), "rubber")
        # steering wheel
        ax = _nrm(np.array([0, 0.42, -0.9]))
        wc = np.array([xw, yd - 0.045, zf - 0.455])
        rr = _nrm(np.cross(ax, (1, 0, 0)))
        R, r = 0.178, 0.017
        ring = []
        for k in range(16):
            t = 2 * math.pi * k / 16
            d = np.array([1, 0, 0]) * math.cos(t) + rr * math.sin(t)
            ring.append([pt.vert(wc + d * (R + r * math.cos(q)) + ax * r * math.sin(q), d * math.cos(q) + ax * math.sin(q)) for q in np.arange(5) * 2 * math.pi / 5])
        for k in range(16):
            for q in range(5):
                pt.face([ring[k][q], ring[k][(q + 1) % 5], ring[(k + 1) % 16][(q + 1) % 5], ring[(k + 1) % 16][q]], "rubber")
        up = rr if rr[1] > 0 else -rr
        hub = [[wc + ax * o + np.array([a, 0, 0]) * k + up * b * k for a, b in rrect(0.15, 0.12, 0.035, 1)] for o, k in ((-0.05, 0.8), (-0.005, 1.0), (0.006, 0.8))]
        loft(pt, hub, K, cap=(False, True))
        for e in (np.array([1.0, 0, 0]), np.array([-1.0, 0, 0]), -up):
            pt.beam(wc + e * 0.05 - ax * 0.012, wc + e * R - ax * 0.004, 0.04, 0.014, K, ax)
        pt.cyl(wc - ax * 0.05, wc - ax * 0.24, 0.035, 8, K)
        for e in (-1, 1):
            pt.beam(wc - ax * 0.09 + np.array([e * 0.03, 0, 0]), wc - ax * 0.08 + np.array([e * 0.16, 0.01, 0]), 0.014, 0.014, K, ax)

        # seats: cushion and backrest with raised bolsters, headrest on two posts
        def section(w, d, bol, n=5):
            """Across a cushion: the front face n points (bolsters stand `bol` proud), then two behind."""
            xs = np.linspace(-1, 1, n + 2)
            f = [(x * w / 2 * (0.97 if abs(x) == 1 else 1), (bol if 0.5 < abs(x) < 0.95 else (bol * 0.2 if abs(x) == 1 else 0))) for x in xs]
            return f + [(w / 2 * 0.92, -d), (-w / 2 * 0.92, -d)]

        def seat(h, w, front=True):
            b = _nrm(np.array([0, 1, -0.27 if front else -0.32]))       # along the backrest
            nrm = _nrm(np.cross(np.array([1.0, 0, 0]), b))
            nrm = nrm if nrm[2] > 0 else -nrm
            x = np.array([1.0, 0, 0])
            base = np.array([h[0], h[1], h[2] - 0.13])
            bb = 0.032 if front else 0.02
            zh = base[2] + b[2] * 0.74
            fit = 1.0 if front else min(1.0, (float(s.hi(zh)) - 0.075 - base[1]) / (0.77 * b[1]))
            b = b * fit
            rg = []
            for t, ws, dd, bo, fw in ((-0.10, 0.9, 0.09, 0.4, -0.01), (0.04, 0.98, 0.11, 0.9, 0.012), (0.2, 1.0, 0.11, 1.0, 0.018), (0.38, 0.98, 0.10, 0.9, 0.004), (0.5, 0.88, 0.085, 0.5, 0.0), (0.565, 0.7, 0.06, 0.0, -0.02)):
                rg.append([base + b * t + x * a + nrm * (c + fw) for a, c in section(w * ws, dd, bb * bo)])
            loft(pt, rg, fabric, crease=0.45)
            fwd, upv = np.array([0, 0.10, 0.995]), np.array([0, 0.995, -0.10])
            rg = []
            cb = np.array([h[0], h[1] - 0.075, h[2] - 0.17])
            for t, ws, uu, bo in ((0.0, 0.96, 0.0, 0.5), (0.14, 1.0, -0.004, 1.0), (0.34, 1.0, 0.004, 1.0), (0.46, 0.96, 0.004, 0.6), (0.52, 0.88, -0.03, 0.0)):
                rg.append([cb + fwd * t + x * a + upv * (c + uu) for a, c in section(w * ws, 0.11, bb * bo)])
            loft(pt, rg, fabric, crease=0.45)
            hc = base + b * 0.665 + nrm * 0.005
            loft(pt, [[hc + x * a * k + b * o + nrm * (c * k) for a, c in rrect(0.26 if front else 0.23, 0.085, 0.035, 1)] for o, k in ((-0.075, 0.82), (-0.03, 1.0), (0.05, 0.96), (0.08, 0.7))], fabric, crease=0.3)
            if front:
                for e in (-0.05, 0.05):
                    pt.cyl(hc + x * e - b * 0.13, hc + x * e - b * 0.06, 0.006, 4, "chrome")
                pt.box((h[0], (fl + h[1] - 0.17) / 2, h[2] + 0.06), (w * 0.8, max(h[1] - 0.17 - fl, 0.02), 0.44), K, skip=((1, -1),))
        for lr in (-1.0, 1.0):
            seat(g.seat(lr), 0.50)
            h = g.seat(lr, True)
            h[2] = max(h[2], zr + 0.36)
            h[0] = lr * min(abs(h[0]), wr_ - 0.29)
            seat(h, 0.56, False)
        hr = g.seat(1.0, True)
        pt.box((0, (fl + hr[1] - 0.09) / 2, hr[2] + 0.04), (2 * wr_ - 0.2, hr[1] - 0.09 - fl, 0.44), fabric, skip=((1, -1),))
        # headlining, visors, interior mirror
        cand = sorted({z["cowl"] - sp["scuttle"], z["hdr_f"] + 0.03, 0.5 * (z["hdr_f"] + z["hdr_r"]), z["hdr_r"], z["rb"] + 0.04,
                       min(d["z0"] for d in s.doors), z["sg_rear"]} | {d["z1"] for d in s.doors})
        cand = [c for c in cand if z["rb"] + 0.03 < c < z["cowl"]]
        tags = ["sh", "g2", "k", "t1", "t2", "c1"]
        P = s.rings(np.array(cand))[:, [s.ALL.index(t) for t in tags], :]
        for sx in (1, -1):
            for i in range(len(cand) - 1):
                zm = 0.5 * (cand[i] + cand[i + 1])
                for j in range(len(tags) - 1):
                    c = s.classify(zm, row_kind(tags[j], tags[j + 1]), tags[j], sx)
                    if c[1] == "glass" or c[0] not in ("Body", "Boot") or c[2] in ("bumper_f", "bumper_r"):
                        continue
                    cen = np.array([0, hip[1] + 0.2, zm])
                    q = [P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]]
                    q = [p * np.array([sx, 1, 1.0]) for p in q]
                    q = [p + _nrm(cen - p) * 0.022 for p in q]
                    pt.flat(q, M, cen - (q[0] + q[2]) * 0.5)
        zm = z["hdr_f"] + 0.10
        pt.box((0, float(s.hi(zm)) - 0.10, zm - 0.03), (0.22, 0.055, 0.025), K, mats={(2, -1): "chrome"})
        # door cards with an armrest and a pull
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            zz = np.linspace(d["z0"] + 0.012, d["z1"] - 0.012, 3)
            Pd = s.rings(zz)[:, [s.ALL.index(t) for t in ("s1", "s3", "sh")], :] * np.array([sx, 1, 1.0])
            dp = s.part(d["node"])
            for i in range(2):
                for j in range(2):
                    q = [Pd[i, j], Pd[i + 1, j], Pd[i + 1, j + 1], Pd[i, j + 1]]
                    dp.flat([p - np.array([sx * (0.052 if j == 0 or p[1] < Pd[0, 2, 1] - 0.02 else 0.04), 0, 0]) for p in q], M if j == 0 else K, (-sx, 0, 0))
            for i in range(2):      # the ledge under the window, so the inside of the outer skin never shows
                a, b = Pd[i, 2] - np.array([sx * 0.004, 0.004, 0]), Pd[i + 1, 2] - np.array([sx * 0.004, 0.004, 0])
                dp.flat([a, b, b - np.array([sx * 0.037, 0, 0]), a - np.array([sx * 0.037, 0, 0])], K, (0, 1, 0))
            za, zb = d["z0"] + 0.16, d["z1"] - (0.38 if not d["rear"] else 0.2)
            x = float(Pd[1, 1, 0]) - sx * 0.075
            yy = hip[1] + 0.09
            loft(dp, [[(x + a * k, yy + b * k, zq) for a, b in rrect(0.065, 0.055, 0.016, 1)] for zq, k in ((za, 0.8), (za + 0.03, 1), (zb - 0.03, 1), (zb, 0.8))], K)
            dp.box((x + sx * 0.005, yy + 0.085, zb - 0.05), (0.02, 0.022, 0.10), "chrome")

    def fold_materials(s, a, b):
        for p in s.parts.values():
            p.m = [b if m == a else m for m in p.m]

    def make(s, prefix="", glass=None):
        for p in s.parts.values():      # drop vertices no face uses any more
            used = sorted({i for f in p.f for i in f})
            mp = {o: k for k, o in enumerate(used)}
            p.v, p.n, p.uv = [p.v[i] for i in used], [p.n[i] for i in used], [p.uv[i] for i in used]
            p.f = [tuple(mp[i] for i in f) for f in p.f]
        return super().make(prefix, glass)


# ================================================================================================ wheels
# Same space as car_wheels.glb: unit radius, axle along x, outer face +x, 0.68 wide.
WHEELS_D = ["Wheel_Vee7", "Wheel_Patrol", "Wheel_Fan12"]


def wheel_part(design, lod=0):
    if design not in WHEELS_D:
        return _wheel0(design, lod)
    pt = Part()
    c, X = (0, 0, 0), np.array([1.0, 0, 0])
    Rr = {"Wheel_Vee7": 0.70, "Wheel_Patrol": 0.66, "Wheel_Fan12": 0.735}[design]
    segs = 24 if lod == 0 else 12
    if lod:
        pt.revolve([(Rr, -0.32), (1.0, -0.3), (1.0, 0.3), (Rr, 0.3)], c, segs, "rubber")
        pt.revolve([(Rr, 0.3), (Rr - 0.05, 0.2)], c, segs, "rim")
        pt.revolve([(Rr - 0.05, 0.2), (0.0, 0.24)], c, segs, "rim" if design == "Wheel_Patrol" else "hub")
        if design != "Wheel_Patrol":
            for k in range(7 if design == "Wheel_Vee7" else 6):
                a = 2 * math.pi * k / (7 if design == "Wheel_Vee7" else 6)
                d = np.array([0, math.cos(a), math.sin(a)])
                t = np.cross(X, d)
                pt.flat([d * 0.0 - t * 0.09 + X * 0.27, d * 0.0 + t * 0.09 + X * 0.27, d * (Rr - 0.04) + t * 0.09 + X * 0.27, d * (Rr - 0.04) - t * 0.09 + X * 0.27], "rim", X)
        return pt
    pt.revolve([(Rr, -0.31), (0.88, -0.34), (0.985, -0.27), (1.0, -0.2), (1.0, 0.2), (0.985, 0.27), (0.9, 0.33), (0.8, 0.342), (Rr, 0.3)], c, segs, "rubber")
    pt.revolve([(Rr, 0.3), (Rr - 0.012, 0.322), (Rr - 0.04, 0.3), (Rr - 0.055, 0.25)], c, segs, "rim")
    pt.revolve([(Rr - 0.055, 0.25), (Rr - 0.1, -0.2)], c, segs, "hub")
    pt.revolve([(Rr - 0.1, -0.16), (0.0, -0.16)], c, segs, "hub")

    def spoke(a0, a1, r0, r1, w0, w1, x0, x1, ridge, mat="rim"):
        d0 = np.array([0, math.cos(a0), math.sin(a0)])
        d1 = np.array([0, math.cos(a1), math.sin(a1)])
        t0, t1 = np.cross(X, d0), np.cross(X, d1)
        A, B = d0 * r0 + X * x0, d1 * r1 + X * x1
        for sg in (-1, 1):
            q = [A + X * ridge, B + X * ridge * 0.6, B + t1 * sg * w1 / 2, A + t0 * sg * w0 / 2]
            pt.flat(q, mat, X)
            pt.flat([q[3], q[2], q[2] - X * 0.10, q[3] - X * 0.10], mat, t0 * sg)
    if design == "Wheel_Vee7":          # seven open V spokes
        for k in range(7):
            a = 2 * math.pi * k / 7
            for sg in (-1, 1):
                spoke(a + sg * 0.10, a + sg * 0.30, 0.13, Rr - 0.045, 0.075, 0.06, 0.225, 0.255, 0.018)
        pt.revolve([(0.2, 0.17), (0.19, 0.24), (0.11, 0.262), (0.09, 0.255), (0, 0.262)], c, 14, "rim")
    elif design == "Wheel_Fan12":       # twelve swept blades, dark between
        for k in range(12):
            a = 2 * math.pi * k / 12
            spoke(a, a + 0.24, 0.15, Rr - 0.045, 0.06, 0.15, 0.22, 0.262, 0.012)
        pt.revolve([(0.19, 0.15), (0.18, 0.235), (0.10, 0.25), (0, 0.255)], c, 14, "rim")
    else:                               # a plain fleet wheel: dished steel with eight round-cornered slots
        pt.revolve([(Rr - 0.05, 0.25), (0.52, 0.16), (0.42, 0.18), (0.30, 0.235), (0.18, 0.245), (0.14, 0.31), (0, 0.315)], c, segs, "rim")
        for k in range(8):
            a = 2 * math.pi * k / 8
            d = np.array([0, math.cos(a), math.sin(a)])
            t = np.cross(X, d)
            q = [d * 0.50 + (d * u + t * v) + X * 0.182 for u, v in rrect(0.10, 0.17, 0.045, 1)]
            cc = d * 0.5 + X * 0.182
            for i in range(len(q)):
                pt.flat([cc, q[i], q[(i + 1) % len(q)]], "hub", X)
        for k in range(5):
            a = 2 * math.pi * k / 5
            d = np.array([0, math.cos(a), math.sin(a)])
            pt.cyl(d * 0.255 + X * 0.235, d * 0.255 + X * 0.262, 0.022, 6, "chrome", cap_b="chrome")
    return pt


_wheel0 = C.wheel_part
C.wheel_part = wheel_part
