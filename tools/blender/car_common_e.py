# Medway Drive car bodies, set E (hatch, civic, golf rebuilt): car_common.py as extended by car_common_c.py
# (blunt ends closed by sheets, pads, cabin), plus creased rows, slabs on the shell, reflector lamps, a five-door
# cabin with a rear bench, linings. Used by car_build_e.py; see docs/CAR_BODIES_e.md. The original header follows.
#
# Medway Drive car bodies: shared generator for tools/blender/car_build.py and car_wheels.py.
#
# A body is one analytic surface: stations along the car, each a half ring of 16 named rows from the floor
# centre line (c0) round the sill (s0), the body side (s1..s4), the shoulder (sh), the side glass (g1, g2),
# the roof / wing edge (k) and across the top to the centre line (c1). The surface is sampled at three
# densities (LOD0, LOD1, LOD2), cut into panels along stations and rows (doors, bonnet, boot, glass, bumpers)
# with real shut lines, and dressed with parts that are ray-cast onto it (lamps, grilles, strips).
#
# Coordinates in this file are the GAME's body space (scripts/car_model.gd): x across (driver = right-hand
# drive = -x), y up from the ground, z forward (nose +z). to_bl() turns that into Blender (x, -z, y); the
# glTF exporter's Y-up conversion turns it back, so a .glb drops into the game nose towards +Z.
import bpy, math, os, sys, json, struct, re, shutil, time, tempfile
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")
PREVIEWS = os.path.join(HERE, "previews")
TEX = os.path.join(ROOT, "assets", "textures", "car")
TMP = os.path.join(tempfile.gettempdir(), "md_car_e")
for _d in (MODELS, PREVIEWS, TEX, TMP):
    os.makedirs(_d, exist_ok=True)

_LOG = [None]
_T0 = time.time()


def log_to(path):
    _LOG[0] = path
    open(path, "w").close()


def log(*a):
    s = "[%6.1fs] " % (time.time() - _T0) + " ".join(str(x) for x in a)
    print(s)
    if _LOG[0]:
        with open(_LOG[0], "a", encoding="utf-8") as f:
            f.write(s + "\n")


# ============================================================================================ the game's numbers
# Copied from scripts/car_model.gd STYLES (hw, wz, wr, len, profiles); the functions below are ports of the
# ones the game uses to place doors, seats, sills and the tailpipe, so the models fit what the game expects.

GAME = {
    "hatch": dict(hw=0.87, wz=1.27, wr=0.31, len=4.0,
                  shell=[[2.18, 0.32], [2.24, 0.56], [2.1, 0.8], [0.95, 0.93], [-1.9, 0.97], [-2.15, 0.88], [-2.2, 0.34]],
                  glass=[[0.98, 0.92], [0.15, 1.36], [-1.55, 1.38], [-1.95, 0.96]],
                  roof=[[0.2, 1.35], [-1.53, 1.37], [-1.5, 1.44], [0.12, 1.42]]),
    "civic": dict(hw=0.9, wz=1.365, wr=0.325, len=4.52,
                  shell=[[2.25, 0.3], [2.31, 0.52], [2.12, 0.76], [1.02, 0.9], [-1.9, 0.98], [-2.22, 0.86], [-2.27, 0.32]],
                  glass=[[1.04, 0.89], [0.08, 1.35], [-1.05, 1.37], [-2.12, 0.98]],
                  roof=[[0.12, 1.34], [-1.02, 1.36], [-1.0, 1.42], [0.05, 1.41]]),
    "fiesta": dict(hw=0.865, wz=1.245, wr=0.31, len=3.98,
                   shell=[[1.97, 0.32], [2.03, 0.56], [1.88, 0.8], [0.86, 0.93], [-1.74, 0.99], [-1.97, 0.9], [-2.0, 0.34]],
                   glass=[[0.9, 0.92], [0.12, 1.4], [-1.42, 1.42], [-1.78, 0.99]],
                   roof=[[0.17, 1.39], [-1.4, 1.41], [-1.37, 1.48], [0.1, 1.46]]),
    "golf": dict(hw=0.895, wz=1.31, wr=0.32, len=4.22,
                 shell=[[2.1, 0.32], [2.16, 0.57], [2.02, 0.81], [0.94, 0.94], [-1.88, 0.99], [-2.08, 0.9], [-2.12, 0.34]],
                 glass=[[0.97, 0.93], [0.2, 1.41], [-1.6, 1.43], [-1.92, 0.99]],
                 roof=[[0.24, 1.4], [-1.58, 1.42], [-1.55, 1.49], [0.16, 1.47]]),
    "wedge": dict(hw=1.015, wz=1.35, wr=0.35, doors=2, len=4.8,
                  shell=[[2.32, 0.24], [2.36, 0.4], [1.25, 0.66], [0.42, 0.74], [-1.55, 0.82], [-2.22, 0.78], [-2.3, 0.3]],
                  glass=[[0.62, 0.71], [-0.28, 1.1], [-1.0, 1.12], [-1.68, 0.84]],
                  roof=[[-0.28, 1.09], [-0.98, 1.11], [-0.96, 1.16], [-0.26, 1.14]]),
    "gt": dict(hw=0.975, wz=1.34, wr=0.35, doors=2, len=4.66,
               shell=[[2.36, 0.3], [2.41, 0.52], [2.22, 0.7], [0.55, 0.84], [-1.75, 0.9], [-2.3, 0.82], [-2.36, 0.32]],
               glass=[[0.56, 0.83], [-0.22, 1.23], [-1.0, 1.25], [-1.86, 0.9]],
               roof=[[-0.22, 1.22], [-0.98, 1.24], [-0.95, 1.29], [-0.2, 1.27]]),
    # batch 2 (tools/blender/car_build2.py)
    "van": dict(hw=1.0, wz=1.7, wr=0.36, doors=2, len=5.3, sill_y=0.3,
                shell=[[2.63, 0.4], [2.67, 0.72], [2.52, 1.02], [1.78, 1.14], [0.62, 1.16], [0.5, 2.1], [-2.58, 2.13], [-2.65, 2.05], [-2.65, 0.42]],
                glass=[[1.76, 1.12], [1.0, 1.96], [0.56, 1.98], [0.56, 1.12]],
                roof=[[1.02, 1.95], [0.48, 1.98], [0.48, 2.09], [0.98, 2.05]]),
    "suv": dict(hw=0.93, wz=1.37, wr=0.37, len=4.55, sill_y=0.36,
                shell=[[2.25, 0.44], [2.29, 0.74], [2.14, 0.99], [1.0, 1.11], [-1.95, 1.16], [-2.24, 1.06], [-2.28, 0.46]],
                glass=[[1.03, 1.1], [0.22, 1.58], [-1.75, 1.6], [-2.1, 1.15]],
                roof=[[0.26, 1.57], [-1.73, 1.59], [-1.71, 1.68], [0.2, 1.66]]),
    "pickup": dict(hw=0.94, wz=1.6, wzr=1.55, wr=0.38, doors=2, len=5.1, sill_y=0.4,
                   shell=[[2.55, 0.42], [2.6, 0.78], [2.47, 1.04], [1.17, 1.14], [-2.45, 1.17], [-2.52, 1.08], [-2.55, 0.44]],
                   glass=[[1.19, 1.13], [0.49, 1.68], [-0.43, 1.7], [-0.55, 1.16]],
                   roof=[[0.53, 1.67], [-0.43, 1.69], [-0.43, 1.76], [0.45, 1.74]]),
    "smallvan": dict(hw=0.915, wz=1.5, wzr=1.3, wr=0.32, doors=2, len=4.3, sill_y=0.26,
                     shell=[[2.15, 0.36], [2.2, 0.62], [2.07, 0.88], [1.17, 1.0], [-0.17, 1.02], [-0.25, 1.72], [-2.07, 1.74], [-2.15, 1.66], [-2.15, 0.38]],
                     glass=[[1.19, 0.99], [0.55, 1.66], [-0.21, 1.68], [-0.21, 1.0]],
                     roof=[[0.57, 1.65], [-0.25, 1.68], [-0.25, 1.74], [0.51, 1.71]]),
    # CarModel.TRAFFIC_ONLY
    "bus": dict(hw=1.27, wz=2.8, wzr=2.6, wr=0.5, len=10.8, sill_y=0.36, door=True,
                shell=[[5.38, 0.44], [5.42, 0.9], [5.36, 1.3], [-5.34, 1.3], [-5.4, 1.2], [-5.42, 0.46]],
                glass=[[5.36, 1.26], [5.3, 2.56], [-5.3, 2.56], [-5.36, 1.26]],
                roof=[[5.3, 2.52], [-5.3, 2.52], [-5.28, 3.02], [5.24, 3.02]]),
}


def _clamp(v, a, b):
    return max(a, min(b, v))


class Game:
    def __init__(s, key):
        st = GAME[key]
        s.key, s.st = key, st
        sh = st["shell"]
        s.k = st["len"] / (sh[0][0] - sh[-1][0])
        s.hw, s.wz, s.wr, s.len = st["hw"], st["wz"], st["wr"], st["len"]
        s.wzr = st.get("wzr", s.wz)
        s.bus = bool(st.get("door", False))
        s.four = not s.bus and st.get("doors", 4) >= 4
        s.sill_y = st.get("sill_y", 0.225)
        s.glass = [(q[0] * s.k, q[1]) for q in st["glass"]]
        s.roof = [(q[0] * s.k, q[1]) for q in st["roof"]]
        s.roof_top = max(q[1] for q in st["roof"] + st["shell"])
        raw = [[q[0] * s.k, q[1]] for q in sh]
        n = len(raw)
        raw[0][1] -= 0.12
        raw[n - 1][1] -= 0.12
        out = [tuple(raw[0])]
        lerp = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        for i in range(n - 1):
            if i > 0:
                out.append(lerp(raw[i], raw[i + 1], 0.25))
            if i < n - 2:
                out.append(lerp(raw[i], raw[i + 1], 0.75))
        out.append(tuple(raw[n - 1]))
        s.shell = out
        s.z1 = sh[0][0] * s.k
        s.z0 = sh[-1][0] * s.k

    def reach(s, pts, y, d):
        best = -1e9
        n = len(pts)
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            if (a[1] - y) * (b[1] - y) > 0 or abs(b[1] - a[1]) < 1e-4:
                continue
            best = max(best, d * (a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1])))
        if best == -1e9:
            best = max(d * q[0] for q in pts)
        return d * best

    def half(s, z):
        u = _clamp(abs(z - (s.z0 + s.z1) * 0.5) / ((s.z1 - s.z0) * 0.5), 0.0, 1.0)
        return s.hw * (1.0 - 0.1 * u ** 3)

    def b_pillar(s):
        g = s.glass
        zb = (g[1][0] + g[2][0]) * 0.5 - 0.12
        zb = min(zb, max(g[1][0] - 0.63, g[2][0] + 0.1))
        cap = g[0][0] - 0.06 - _clamp(0.3 * s.len, 1.05, 1.4)
        if zb < cap:
            zb = max(zb, min(cap, g[1][0] - 0.63))
        if s.four:
            flen = _clamp(0.27 * s.len, 1.0, 1.25)
            zb = min(g[0][0] - 0.06 - flen, g[1][0] - 0.47 - 0.15)
        return zb

    def rear_door_end(s):
        return max(-s.wzr - 0.05, s.glass[-1][0] + 0.3)

    def doors(s):
        out = []
        if s.bus:   # CarModel.doors_of(): one glazed door on the kerb side, just behind the front wheel
            dz = s.wz - s.wr - 0.75
            d = dict(node="Door_FL", game="passenger", lr=1.0, z0=dz - 0.55, z1=dz + 0.55, rear=False)
            d["hinge"] = np.array([s.half(d["z1"]), 0.0, d["z1"]])
            return [d]
        zf = s.glass[0][0] - 0.06
        zb = s.b_pillar()
        for lr in (-1.0, 1.0):
            out.append(dict(node="Door_FR" if lr < 0 else "Door_FL", game="driver" if lr < 0 else "passenger",
                            lr=lr, z0=zb + 0.06, z1=zf, rear=False))
        if s.four:
            zr = s.rear_door_end()
            for lr in (-1.0, 1.0):
                out.append(dict(node="Door_RR" if lr < 0 else "Door_RL", game="rear_driver" if lr < 0 else "rear_passenger",
                                lr=lr, z0=zr, z1=zb - 0.06, rear=True))
        for d in out:
            d["hinge"] = np.array([d["lr"] * s.half(d["z1"]), 0.0, d["z1"]])
        return out

    def seat(s, lr, rear=False):
        z = s.glass[1][0] - 0.47 - (0.8 if rear else 0.0)
        if s.bus:   # CarModel.seat_point(): just inside the game's door
            return np.array([lr * (s.hw - 0.6), 0.9, s.wz - s.wr - 0.75])
        return np.array([lr * 0.42 * s.hw, s.roof_top - 0.84, z])

    def exhaust(s):
        return np.array([-(s.hw - 0.3), 0.21, s.reach(s.shell, 0.24, -1.0) - 0.03])

    def sills(s):
        y = s.sill_y - 0.035
        return np.array([-(s.hw - 0.05), y, 0.0]), np.array([s.hw - 0.05, y, 0.0])


# ============================================================================================ small maths

def chain(pts):
    """A side-view chain [(z, y, cut), ...] (z falling) with its corners cut off by `cut` along each side and
    rounded; returns (z rising, y) arrays for np.interp."""
    P = [np.array(p[:2], float) for p in pts]
    out = []
    n = len(P)
    for i, p in enumerate(pts):
        c = p[2] if len(p) > 2 else 0.0
        if i == 0 or i == n - 1 or c <= 0:
            out.append(P[i])
            continue
        a, b, d = P[i - 1], P[i], P[i + 1]
        la, ld = np.linalg.norm(a - b), np.linalg.norm(d - b)
        s0 = b + (a - b) / la * min(c, 0.48 * la)
        e0 = b + (d - b) / ld * min(c, 0.48 * ld)
        for t in np.linspace(0, 1, 11):
            out.append((1 - t) ** 2 * s0 + 2 * t * (1 - t) * b + t * t * e0)
    arr = np.array(out)[::-1]
    z = arr[:, 0].copy()
    for i in range(1, len(z)):
        if z[i] <= z[i - 1]:
            z[i] = z[i - 1] + 1e-6
    return z, arr[:, 1]


class Curve1:
    """A smoothed piecewise-linear function of z (or a constant)."""

    def __init__(s, pts, win=0.3):
        if not isinstance(pts, (list, tuple)):
            s.c = float(pts)
            return
        s.c = None
        pts = sorted(pts)
        zs = np.arange(-3.5, 3.5, 0.004)
        y = np.interp(zs, [p[0] for p in pts], [p[1] for p in pts])
        k = max(int(win / 0.004) | 1, 3)
        w = np.hanning(k + 2)[1:-1]
        w /= w.sum()
        s.z, s.y = zs, np.convolve(np.pad(y, (k // 2, k // 2), "edge"), w, "valid")

    def __call__(s, z):
        if s.c is not None:
            return np.full(np.shape(z), s.c) if np.ndim(z) else s.c
        return np.interp(z, s.z, s.y)


def _sm(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _nrm(v):
    L = np.linalg.norm(v)
    return v / L if L > 1e-12 else v


def to_bl(p):
    return (float(p[0]), float(-p[2]), float(p[1]))


def poly_at(poly, u):
    """Point at fraction u (0..1 by length) along a 2D polyline."""
    P = np.array(poly, float)
    if len(P) == 1:
        return P[0]
    d = np.linalg.norm(np.diff(P, axis=0), axis=1)
    c = np.concatenate([[0], np.cumsum(d)])
    t = u * c[-1]
    return np.array([np.interp(t, c, P[:, 0]), np.interp(t, c, P[:, 1])])


WHITE = (0.02, 0.02)   # paint atlas: a white texel for small painted parts
DARK = (0.07, 0.02)    # paint atlas: a dark texel for panel edges inside shut lines


# ============================================================================================ geometry holder

class Part:
    """Triangles and quads of one node, in game coordinates, with their own normals and UVs."""

    def __init__(s):
        s.v, s.n, s.uv, s.f, s.m = [], [], [], [], []

    def vert(s, p, n, uv=WHITE):
        s.v.append(np.array(p, float))
        s.n.append(np.array(n, float))
        s.uv.append(uv)
        return len(s.v) - 1

    def face(s, idx, mat, ref=None):
        P = [s.v[i] for i in idx]
        g = np.cross(P[2] - P[0], P[3] - P[1]) if len(idx) == 4 else np.cross(P[1] - P[0], P[2] - P[0])
        if ref is None:
            ref = sum(s.n[i] for i in idx)
        if np.dot(g, ref) < 0:
            idx = idx[::-1]
        s.f.append(tuple(idx))
        s.m.append(mat)

    def flat(s, pts, mat, ref, uv=WHITE):
        pts = [np.array(p, float) for p in pts]
        g = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        if len(pts) == 4:
            g = np.cross(pts[2] - pts[0], pts[3] - pts[1])
        if np.dot(g, ref) < 0:
            pts = pts[::-1]
            g = -g
        g = _nrm(g)
        s.f.append(tuple(s.vert(p, g, uv) for p in pts))
        s.m.append(mat)

    def obox(s, c, axes, size, mat, uv=WHITE, skip=(), mats=None):
        c = np.array(c, float)
        ax = [np.array(a, float) for a in axes]
        h = [size[i] * 0.5 for i in range(3)]
        for i in range(3):
            for sg in (-1, 1):
                if (i, sg) in skip:
                    continue
                u, v = ax[(i + 1) % 3] * h[(i + 1) % 3], ax[(i + 2) % 3] * h[(i + 2) % 3]
                m = c + ax[i] * h[i] * sg
                s.flat([m - u - v, m + u - v, m + u + v, m - u + v], (mats or {}).get((i, sg), mat), ax[i] * sg, uv)

    def box(s, c, size, mat, uv=WHITE, skip=(), mats=None):
        s.obox(c, ((1, 0, 0), (0, 1, 0), (0, 0, 1)), size, mat, uv, skip, mats)

    def beam(s, a, b, w, h, mat, up=(0, 1, 0), uv=WHITE):
        a, b = np.array(a, float), np.array(b, float)
        f = b - a
        L = np.linalg.norm(f)
        if L < 1e-5:
            return
        f /= L
        r = np.cross(np.array(up, float), f)
        if np.linalg.norm(r) < 1e-4:
            r = np.cross(np.array((1.0, 0, 0)), f)
        r = _nrm(r)
        u = np.cross(f, r)
        s.obox((a + b) * 0.5, (r, u, f), (w, h, L), mat, uv)

    def cyl(s, a, b, r, segs, mat, r2=None, cap_a=None, cap_b=None, uv=WHITE):
        a, b = np.array(a, float), np.array(b, float)
        f = _nrm(b - a)
        x = np.cross(f, (0, 1, 0))
        if np.linalg.norm(x) < 1e-4:
            x = np.cross(f, (1, 0, 0))
        x = _nrm(x)
        y = np.cross(f, x)
        r2 = r if r2 is None else r2
        ia, ib = [], []
        for k in range(segs):
            t = 2 * math.pi * k / segs
            d = x * math.cos(t) + y * math.sin(t)
            ia.append(s.vert(a + d * r, d, uv))
            ib.append(s.vert(b + d * r2, d, uv))
        for k in range(segs):
            k2 = (k + 1) % segs
            s.face([ia[k], ia[k2], ib[k2], ib[k]], mat)
        for cm, c0, rr, sg in ((cap_a, a, r, -1), (cap_b, b, r2, 1)):
            if cm:
                ring = [c0 + (x * math.cos(2 * math.pi * k / segs) + y * math.sin(2 * math.pi * k / segs)) * rr for k in range(segs)]
                cc = s.vert(c0, f * sg, uv)
                ids = [s.vert(p, f * sg, uv) for p in ring]
                for k in range(segs):
                    s.face([cc, ids[k], ids[(k + 1) % segs]], cm, f * sg)

    def revolve(s, prof, c, segs, mat, out=1.0, a0=0.0, a1=2 * math.pi, uv=WHITE):
        """Turn a profile [(radius, along x), ...] about the x axis through c. `out` +1: normals to the left of
        the profile's direction of travel turned outwards (r up, x forward), -1 the other way."""
        c = np.array(c, float)
        pr = np.array(prof, float)
        n2 = []
        for i in range(len(pr)):
            t = pr[min(i + 1, len(pr) - 1)] - pr[max(i - 1, 0)]
            n2.append(_nrm(np.array([t[1], -t[0]])) * out)   # (dr, dx) -> normal (n_r, n_x)
        closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
        cols = segs if closed else segs + 1
        idx = []
        for k in range(cols):
            a = a0 + (a1 - a0) * k / segs
            ca, sa = math.cos(a), math.sin(a)
            col = []
            for i in range(len(pr)):
                r, x = pr[i]
                col.append(s.vert(c + np.array([x, r * ca, r * sa]), (n2[i][1], n2[i][0] * ca, n2[i][0] * sa), uv))
            idx.append(col)
        for k in range(segs):
            k2 = (k + 1) % cols
            for i in range(len(pr) - 1):
                if pr[i][0] < 1e-6 and pr[i + 1][0] < 1e-6:
                    continue
                if pr[i][0] < 1e-6:
                    s.face([idx[k][i], idx[k][i + 1], idx[k2][i + 1]], mat)
                elif pr[i + 1][0] < 1e-6:
                    s.face([idx[k][i], idx[k][i + 1], idx[k2][i]], mat)
                else:
                    s.face([idx[k][i], idx[k][i + 1], idx[k2][i + 1], idx[k2][i]], mat)

    def blob(s, c, rad, mat, segs=8, rings=4, flat_axis=None, uv=WHITE):
        """A low-poly ellipsoid; flat_axis=(axis index, sign, factor) squashes one half."""
        c = np.array(c, float)
        rad = np.array(rad, float)
        grid = []
        for i in range(rings + 1):
            ph = math.pi * i / rings
            row = []
            for k in range(segs):
                th = 2 * math.pi * k / segs
                d = np.array([math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)])
                p = d * rad
                nn = _nrm(d / rad)
                if flat_axis and d[flat_axis[0]] * flat_axis[1] > 0:
                    p[flat_axis[0]] *= flat_axis[2]
                    nn = _nrm(nn + np.eye(3)[flat_axis[0]] * flat_axis[1] * 1.5)
                row.append(s.vert(c + p, nn, uv))
            grid.append(row)
        for i in range(rings):
            for k in range(segs):
                k2 = (k + 1) % segs
                if i == 0:
                    s.face([grid[0][0], grid[1][k], grid[1][k2]], mat)
                elif i == rings - 1:
                    s.face([grid[i][k], grid[i][k2], grid[rings][0]], mat)
                else:
                    s.face([grid[i][k], grid[i][k2], grid[i + 1][k2], grid[i + 1][k]], mat)

    def pad(s, c, axes, size, r, mat, uv=WHITE):
        """A box with chamfered edges and rounded shading (44 triangles): cushions, housings, handles."""
        c = np.array(c, float)
        ax = [np.array(a, float) for a in axes]
        h = [size[k] * 0.5 for k in range(3)]
        r = min(r, 0.45 * min(size))
        V = {}
        for q in [(a, b, d) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]:
            for f in range(3):
                p = c + sum(ax[k] * q[k] * (h[k] - (0 if k == f else r)) for k in range(3))
                V[q, f] = s.vert(p, _nrm(sum(ax[k] * q[k] * (1.0 if k == f else 0.3) for k in range(3))), uv)
        for f in range(3):
            u, v = (f + 1) % 3, (f + 2) % 3

            def q3(a, b, d):
                t = [0, 0, 0]
                t[f], t[u], t[v] = a, b, d
                return tuple(t)
            for sg in (-1, 1):
                s.face([V[q3(sg, a, b), f] for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], mat)
            for a in (-1, 1):
                for b in (-1, 1):     # the edge along axis f between faces u and v
                    s.face([V[q3(-1, a, b), u], V[q3(1, a, b), u], V[q3(1, a, b), v], V[q3(-1, a, b), v]], mat)
        for q in [(a, b, d) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]:
            s.face([V[q, 0], V[q, 1], V[q, 2]], mat)

    def tris(s):
        return sum(len(f) - 2 for f in s.f)

    def split(s, fn, mat_to, mats=("paint",)):
        """Livery: faces of materials `mats` become `mat_to` where fn(point) > 0; faces that straddle the line
        fn = 0 are cut along it (new vertices take interpolated normals and UVs)."""
        F, M = [], []
        cache = {}

        def cut(a, b, fa, fb):
            key = (min(a, b), max(a, b))
            if key not in cache:
                t = fa / (fa - fb)
                cache[key] = s.vert(s.v[a] + (s.v[b] - s.v[a]) * t, _nrm(s.n[a] + (s.n[b] - s.n[a]) * t),
                                    tuple(np.array(s.uv[a]) + (np.array(s.uv[b]) - np.array(s.uv[a])) * t))
            return cache[key]

        for f, m in zip(s.f, s.m):
            if m not in mats:
                F.append(f)
                M.append(m)
                continue
            d = [float(fn(s.v[i])) for i in f]
            if min(d) >= -1e-5:
                F.append(f)
                M.append(mat_to)
                continue
            if max(d) <= 1e-5:
                F.append(f)
                M.append(m)
                continue
            pos, neg = [], []
            n = len(f)
            for k in range(n):
                a, b = f[k], f[(k + 1) % n]
                fa, fb = d[k], d[(k + 1) % n]
                (pos if fa >= 0 else neg).append(a)
                if (fa >= 0) != (fb >= 0):
                    c = cut(a, b, fa, fb)
                    pos.append(c)
                    neg.append(c)
            for lst, mm in ((pos, mat_to), (neg, m)):
                if len(lst) >= 3:
                    for k in range(1, len(lst) - 1):
                        F.append((lst[0], lst[k], lst[k + 1]))
                        M.append(mm)
        s.f, s.m = F, M


# ============================================================================================ materials

MAT = {
    # name: (base rgb, alpha, metallic, roughness, emission rgb or None)
    "paint": ((1, 1, 1), 1, 0.2, 0.35, None),
    "trim_black": ((0.03, 0.03, 0.034), 1, 0.0, 0.6, None),
    "chrome": ((0.86, 0.87, 0.89), 1, 1.0, 0.12, None),
    "glass": ((0.03, 0.045, 0.05), 0.55, 0.3, 0.05, None),
    "glass_lod": ((0.03, 0.045, 0.05), 1, 0.35, 0.05, None),
    "interior": ((0.085, 0.085, 0.095), 1, 0.0, 0.85, None),
    "rubber": ((0.018, 0.018, 0.018), 1, 0.0, 0.9, None),
    "light_head": ((0.92, 0.92, 0.88), 1, 0.3, 0.12, (1.0, 0.97, 0.88)),
    "light_tail": ((0.5, 0.02, 0.02), 1, 0.0, 0.25, (1.0, 0.05, 0.04)),
    "light_ind": ((0.9, 0.42, 0.04), 1, 0.0, 0.25, (1.0, 0.55, 0.05)),
    "light_rev": ((0.86, 0.86, 0.86), 1, 0.0, 0.2, (1.0, 1.0, 1.0)),
    "plate_f": ((0.95, 0.95, 0.92), 1, 0.0, 0.5, None),
    "plate_r": ((0.95, 0.75, 0.1), 1, 0.0, 0.5, None),
    "rim": ((0.74, 0.75, 0.77), 1, 0.9, 0.28, None),
    "hub": ((0.07, 0.07, 0.075), 1, 0.4, 0.5, None),
    "disc": ((0.42, 0.42, 0.43), 1, 0.9, 0.4, None),
    # batch 2: the bus's fixed livery (not tintable; each is its colour times the AO texture), its blank
    # destination display and its saloon; a dull steel for the van and bus wheels; lamp reflectors
    "bus_body": ((0.012, 0.33, 0.47), 1, 0.1, 0.4, None),
    "bus_cream": ((0.83, 0.75, 0.5), 1, 0.1, 0.45, None),
    "bus_skirt": ((0.013, 0.03, 0.11), 1, 0.1, 0.45, None),
    "display": ((0.012, 0.012, 0.014), 1, 0.2, 0.15, None),
    "seat_fabric": ((0.05, 0.09, 0.2), 1, 0.0, 0.95, None),
    "floor_grey": ((0.2, 0.2, 0.21), 1, 0.0, 0.8, None),
    "pole": ((0.9, 0.62, 0.05), 1, 0.3, 0.4, None),
    "steel": ((0.5, 0.51, 0.52), 1, 0.7, 0.45, None),
}
LAMP_GLOW = 0.35   # emission strength written to the file for the four light_* materials
AO_MATS = ["paint", "bus_body", "bus_cream", "bus_skirt"]   # materials whose base colour is multiplied by the AO texture


def material(name, ao_image=None):
    m = bpy.data.materials.get(name)
    if m is not None:
        return m
    col, alpha, metal, rough, emit = MAT[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
        try:
            m.blend_method = "BLEND"
        except Exception:
            pass
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = LAMP_GLOW
    if name == "paint":
        for k, v in (("Coat Weight", 1.0), ("Coat Roughness", 0.05)):
            try:
                b.inputs[k].default_value = v
            except Exception:
                pass
    return m


def paint_texture(img):
    """Plug the AO image straight into the paint's base colour (what the .glb carries)."""
    m = material("paint")
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type in ("TEX_IMAGE", "MIX", "MIX_RGB"):
            nt.nodes.remove(n)
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = img
    tx.name = "ao"
    nt.links.new(tx.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])


def livery_texture(img):
    """The fixed livery materials (bus_*): colour times the AO image. The .glb gets the same as a base colour
    factor and texture (export() writes them)."""
    for name in AO_MATS[1:]:
        m = bpy.data.materials.get(name)
        if m is None:
            continue
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.type in ("TEX_IMAGE", "MIX", "MIX_RGB"):
                nt.nodes.remove(n)
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = img
        tx.name = "ao"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = (*MAT[name][0], 1)
        nt.links.new(tx.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], nt.nodes["Principled BSDF"].inputs["Base Color"])


def paint_tint(rgb):
    """Preview only: multiply the AO texture by a paint colour, as the game's tint does."""
    m = material("paint")
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    tx = nt.nodes.get("ao")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    mix.inputs[7].default_value = (*lin, 1)
    if tx:
        nt.links.new(tx.outputs["Color"], mix.inputs[6])
    else:
        mix.inputs[6].default_value = (1, 1, 1, 1)
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    grey = abs(rgb[0] - rgb[1]) < 0.06 and abs(rgb[1] - rgb[2]) < 0.06
    b.inputs["Metallic"].default_value = 0.45 if grey and rgb[0] < 0.8 else 0.15


def make_object(name, part, origin=(0, 0, 0)):
    origin = np.array(origin, float)
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_bl(p - origin) for p in part.v], [], part.f)
    names = []
    for mn in part.m:
        if mn not in names:
            names.append(mn)
    for mn in names:
        me.materials.append(material(mn))
    mi = [names.index(mn) for mn in part.m]
    me.polygons.foreach_set("material_index", mi)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    uvl = me.uv_layers.new(name="UVMap")
    uvs = np.array(part.uv, np.float32)
    li = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    uvl.data.foreach_set("uv", uvs[li].ravel())
    me.update()
    try:
        me.use_auto_smooth = True
    except Exception:
        pass
    me.normals_split_custom_set_from_vertices([to_bl(_nrm(n)) for n in part.n])
    ob = bpy.data.objects.new(name, me)
    ob.location = to_bl(origin)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def make_empty(name, pos, parent=None):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_size = 0.05
    bpy.context.scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
        ob.location = (Vector(to_bl(pos)) - parent.location)
    else:
        ob.location = to_bl(pos)
    return ob


def reset():
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.lights, bpy.data.cameras):
        for x in list(coll):
            coll.remove(x)


# ============================================================================================ the body surface

ROWS = ["c0", "f1", "f2", "s0", "s1", "s2", "s3", "s4", "sh", "g1", "g2", "k", "t1", "t2", "t3", "c1"]
ROWV = dict(c0=.10, f1=.13, f2=.16, s0=.19, s1=.23, s2=.31, s3=.39, s4=.46, sh=.52, g1=.60, g2=.68, k=.71, t1=.74,
            t2=.82, t3=.90, c1=.98)
LODROWS = {0: ROWS, 1: ["c0", "f2", "s0", "s1", "s2", "s3", "sh", "g2", "k", "t1", "t2", "c1"],
           2: ["c0", "f2", "s0", "s2", "sh", "k", "t2", "c1"]}
GAP = 0.006           # shut line width between two painted panels
FLANGE = 0.012        # how far a panel's edge turns in behind a shut line
GLASS_IN = 0.007      # glass sits this far below the surface, in a rubber seal
GLASS_SEAL = 0.013    # width of that seal

DEFAULTS = dict(wingdrop=0.03, rk=0.02, ins=[0.035, 0.012, 0.004, 0.0, 0.008, 0.035], f2=0.42, flare=0.012,
                arch_clear=0.07, pc=2.2, crown=0.04, tumble=0.34, sail=0.11, rear_frame=0.045, frame_mat="trim_black",
                pillar_mat="trim_black", skirt_mat="paint", bumper_mat="paint", boot_glass=True, pw=0.045, tw=0.05,
                scuttle=0.05, bow=0.0, well=0.42,
                # batch 2 options (the defaults leave batch 1 exactly as it was): sh_min the lowest the shoulder may
                # sit as a fraction of the body height; bow_pow / bow_x1 the plan shape of the bowed nose and tail;
                # hard the least spacing of forced stations; sharp an angle (degrees) above which two faces keep
                # their own normals (a crease); xrows extra rows {name: fraction of the half width} across the
                # top ("t..") and the underside ("f.."); recess {group: (inset, depth, wall material, family)}
                # for cells set into the surface (lamps, intakes, pressed panels); classify a function
                # (car, zm, kind, lowtag, sx) -> (node, material, group) that may call car.classify0
                sh_min=0.55, bow_pow=2.0, bow_x1=None, hard=None, sharp=None, xrows=None, recess=None, classify=None,
                doors=None, head_z0=None, soft_rows=(), centre_split=None, dzmax=0.14,
                # set C: blunt = the shell stops at a full cross-section at both ends and sheets close it; hole(zm, kind)
                # cells that do not exist (the open load bed); warp(car, P, zs) edits the rings; side_f the heights of
                # s3 and s4 between the bumper line and the shoulder; arch_off the rows' least heights above the arch
                hard_rows=(), lodrows=None, blunt=False, fade=0.16, hole=None, warp=None, side_f=(0.42, 0.76), side_abs=None, arch_off=(0.0, 0.022, 0.05, 0.085, 0.115))


def row_kind(lo, up):
    if lo == "c0" or (lo[0] == "f" and lo != "f2"):
        return "floor"
    if lo == "f2":
        return "floorside"
    if lo == "s0":
        return "rocker" if up == "s1" else "side"
    if lo in ("s1", "s2", "s3", "s4"):
        return "side"
    if lo in ("sh", "g1"):
        return "glass"
    if lo == "g2":
        return "rail"
    if lo == "k":
        return "toprail" if up == "t1" else "top"
    return "top"


class Car:
    def __init__(s, spec, lod=0):
        sp = dict(DEFAULTS)
        sp.update(spec)
        s.sp, s.lod, s.key = sp, lod, sp["key"]
        s.g = g = Game(sp["key"])
        s.doors = sp["doors"] or g.doors()
        s.four = g.four
        s.sharp = math.cos(math.radians(sp["sharp"])) if sp["sharp"] else None
        top, fl = {"t2": 0.55, "t3": 0.26}, {"f1": 0.55}
        for kx, vx in (sp["xrows"] or {}).items():
            (top if kx[0] == "t" else fl)[kx] = vx
        s.topx = sorted(top.items(), key=lambda kv: -kv[1])
        s.flx = sorted(fl.items(), key=lambda kv: kv[1])
        s.ALL = ["c0"] + [kx for kx, _ in s.flx] + ["f2", "s0", "s1", "s2", "s3", "s4", "sh", "g1", "g2", "k", "t1"] + \
                [kx for kx, _ in s.topx] + ["c1"]
        s.rowv = dict(ROWV)
        for kx, vx in s.topx:
            s.rowv[kx] = float(np.interp(vx, [0, 0.26, 0.55, 1.0], [0.98, 0.90, 0.82, 0.74]))
        for kx, vx in s.flx:
            s.rowv[kx] = float(np.interp(vx, [0, 0.55, 1.0], [0.10, 0.13, 0.16]))
        if sp["blunt"]:      # the top of the atlas is kept for the sheets (nose, tail, bed)
            s.rowv = {kk: 0.10 + (vv - 0.10) * 0.60 / 0.88 for kk, vv in s.rowv.items()}
        s.sheets, s.Nov, s.borders = [], {}, []
        s.tw = Curve1(sp["tw"], 0.02)
        s.tz, s.ty = chain(sp["top"])
        s.bz, s.by = chain(sp["bot"])
        s.zT, s.zN = s.tz[0], s.tz[-1]
        s.belt = Curve1(sp["belt"])
        s.crown = Curve1(sp["crown"])
        s.tumble = Curve1(sp["tumble"])
        s.bow = Curve1(sp["bow"], 0.2)
        s.ra = g.wr + sp["arch_clear"]
        s.axles = [g.wz, -g.wzr]
        e = 0.012 if lod == 0 else 0.0
        s.zf_b = g.wz + s.ra + e
        s.zr_b = -(g.wzr + s.ra + e)
        z = s.zones = {}
        for a, b in (("cowl", "cowl"), ("hdr_f", "hdr_f"), ("hdr_r", "hdr_r"), ("rb", "rear_base"), ("bonF", "bon_f"),
                     ("sg_rear", "sg_rear")):
            z[a] = sp[b]
        z["under_f"], z["under_r"] = sp["under"]
        z["zBT_f"] = s.z_at_top(sp["bump_f"], True)
        z["zBT_r"] = s.z_at_top(sp["bump_r"], False)
        z["zTG"] = s.z_at_top(sp["tg_y"], False) if "tg_y" in sp else z["zBT_r"]
        if not sp["boot_glass"]:
            z["boot0"], z["boot1"] = sp["boot"]
        s.parts = {}
        s.origins = {"Bonnet": np.array([0.0, float(s.hi(z["cowl"])), z["cowl"]])}
        hz = z["hdr_r"] if sp["boot_glass"] else z["boot0"]
        s.origins["Boot"] = np.array([0.0, float(s.hi(hz)), hz])
        for d in s.doors:
            s.origins[d["node"]] = d["hinge"]
        s.zs = s.stations()
        s.rows = s.ALL if lod == 0 else (sp["lodrows"] or LODROWS)[lod]
        cols = [s.ALL.index(r) for r in s.rows]
        s.P = s.rings(s.zs)[:, cols, :]
        s._normals()
        s._uvs()
        s._bvh()

    # ---- profile functions
    def hi(s, z):
        return np.interp(z, s.tz, s.ty)

    def lo(s, z):
        return np.interp(z, s.bz, s.by)

    def z_at_top(s, y, front):
        zs = np.linspace(s.zT, s.zN, 4000)
        ok = np.nonzero(s.hi(zs) >= y)[0]
        if len(ok) == 0:
            return s.zN if front else s.zT
        return float(zs[ok[-1]] if front else zs[ok[0]])

    def hwz(s, z):
        z = np.asarray(z, float)
        hw = s.g.hw
        zf, af, pf = s.sp["taper_f"]
        zr, ar, pr = s.sp["taper_r"]
        u = np.clip((z - zf) / (s.zN - zf), 0, 1)
        v = np.clip((zr - z) / (zr - s.zT), 0, 1)
        return hw * (1 - af * u ** pf) * (1 - ar * v ** pr)

    def arch_y(s, z):
        z = np.asarray(z, float)
        out = np.full(z.shape, -1.0)
        lim = s.ra + 1e-6 if s.lod == 0 else s.ra - 1e-6
        for a in s.axles:
            dz = z - a
            m = np.abs(dz) <= lim
            h = np.sqrt(np.maximum(s.ra ** 2 - dz[m] ** 2, 0))
            out[m] = s.g.wr + (np.minimum(h * 1.156, s.ra) if s.lod == 2 else h)      # far model: a flat-topped arch that still clears the tyre
        return out

    def in_arch(s, z):
        return any(abs(z - a) < s.ra for a in s.axles)

    def _base(s, zs):
        sp = s.sp
        lo, hi = s.lo(zs), s.hi(zs)
        H = np.maximum(hi - lo, 1e-3)
        hs = np.clip(H / 0.35, 0, 1)
        ay = s.arch_y(zs)
        ina = ay > 0
        ys = np.minimum(s.belt(zs), hi - sp["wingdrop"] * hs)
        # the wing line stays clear above the bumper line right up to the corners
        ys = np.where(zs > s.zf_b, np.maximum(ys, np.minimum(hi - 0.004, sp["bump_f"] + 0.04)), ys)
        ys = np.where(zs < s.zr_b, np.maximum(ys, np.minimum(hi - 0.004, sp["bump_r"] + 0.04)), ys)
        ys = np.maximum(ys, lo + sp["sh_min"] * H)
        ys = np.where(ina, np.maximum(ys, ay + 0.045), ys)
        return lo, hi, H, hs, ay, ina, ys

    def ys_at(s, z):
        return float(s._base(np.array([z], float))[6][0])

    def rings(s, zs):
        P = s.rings0(zs)
        if s.sp["blunt"]:        # the side crease dies away at the end rings, so the nose and tail sheets meet a straight edge
            zz = np.asarray(zs, float)
            w = np.clip(1 - np.minimum(s.zN - zz, zz - s.zT) / s.sp["fade"], 0, 1)
            a, b, c, d = (s.ALL.index(q) for q in ("s2", "s3", "s4", "sh"))
            for q in (b, c):
                f = (P[:, q, 1] - P[:, a, 1]) / np.maximum(P[:, d, 1] - P[:, a, 1], 1e-6)
                P[:, q, 0] += w * (P[:, a, 0] + (P[:, d, 0] - P[:, a, 0]) * f - P[:, q, 0])
        if s.sp["warp"]:
            s.sp["warp"](s, P, np.asarray(zs, float))
        return P

    def rings0(s, zs):
        sp = s.sp
        zs = np.asarray(zs, float)
        n = len(zs)
        lo, hi, H, hs, ay, ina, ys = s._base(zs)
        hwz = s.hwz(zs)
        yk = hi - s.crown(zs) * hs
        yk = np.maximum(yk, ys + 0.006 * hs)
        ins = sp["ins"]
        xs = hwz - ins[5]
        xk = np.maximum(xs - s.tumble(zs) * (yk - ys) - sp["rk"] * hs, 0.2)
        y2 = lo + (ys - lo) * sp["f2"]
        f = zs > s.zf_b - 1e-6
        y2[f] = np.clip(sp["bump_f"], lo[f] + 0.3 * (ys[f] - lo[f]), lo[f] + 0.88 * (ys[f] - lo[f]))
        r = zs < s.zr_b + 1e-6
        y2[r] = np.clip(sp["bump_r"], lo[r] + 0.3 * (ys[r] - lo[r]), lo[r] + 0.88 * (ys[r] - lo[r]))
        Y = [lo + (y2 - lo) * 0.10, lo + (y2 - lo) * 0.38, y2, y2 + (ys - y2) * sp["side_f"][0], y2 + (ys - y2) * sp["side_f"][1]]
        if sp["side_abs"]:       # the crease follows the shoulder at a fixed distance instead of a share of the height
            for q in (0, 1):
                Y[3 + q] = np.maximum(ys - sp["side_abs"][q], y2 + 0.02 * (q + 1))
        off = sp["arch_off"]
        hs2 = np.clip(H / 0.15, 0, 1)
        for i in range(5):
            Y[i] = np.where(ina, np.maximum(Y[i], ay + off[i]), Y[i])
            Y[i] = np.minimum(Y[i], ys - (5 - i) * 0.006 * hs2)
            Y[i] = np.maximum(Y[i], lo + (i + 1) * 1e-4)
        X = [hwz - ins[i] for i in range(5)]
        fl = sp["flare"]
        X[0] = X[0] + np.where(ina, fl, 0)
        X[1] = X[1] + np.where(ina, fl, 0)
        X[2] = X[2] + np.where(ina, fl * 0.45, 0)
        nf, nt = len(s.flx), len(s.topx)
        P = np.zeros((n, 13 + nf + nt, 3))
        x1 = hwz - 0.10
        P[:, 0] = np.stack([np.zeros(n), lo, zs], 1)
        for i, (_, fx) in enumerate(s.flx):
            P[:, 1 + i] = np.stack([fx * x1, lo, zs], 1)
        o = nf - 1          # column offset against the 16 rows of batch 1
        P[:, 2 + o] = np.stack([x1, lo, zs], 1)
        for i in range(5):
            P[:, 3 + o + i] = np.stack([X[i], Y[i], zs], 1)
        P[:, 8 + o] = np.stack([xs, ys, zs], 1)
        dSK = np.hypot(xs - xk, yk - ys) + 1e-6
        fr = 1 - np.minimum(sp["pw"] / dSK, 0.4)
        P[:, 9 + o] = np.stack([xs + (xk - xs) * 0.5 + 0.006 * hs * np.clip(dSK / 0.3, 0, 1), ys + (yk - ys) * 0.5, zs], 1)
        P[:, 10 + o] = np.stack([xs + (xk - xs) * fr, ys + (yk - ys) * fr, zs], 1)
        P[:, 11 + o] = np.stack([xk, yk, zs], 1)
        pc = sp["pc"]
        tw = np.minimum(s.tw(zs), 0.3 * xk)
        for i, xx in enumerate([xk - tw] + [np.minimum(fx * xk, xk - tw * (1.0 + 0.5 * fx)) for _, fx in s.topx] + [0 * xk]):
            P[:, 12 + o + i] = np.stack([xx, hi + (yk - hi) * (xx / xk) ** pc, zs], 1)
        # plan curvature: the centre line runs ahead of the corners at the nose and screen, behind at the tail
        bw = s.bow(zs)
        ew = np.where(zs > s.zf_b, _sm((zs - s.zf_b) / (0.6 * (s.zN - s.zf_b))),
                      np.where(zs < s.zr_b, _sm((s.zr_b - zs) / (0.6 * (s.zr_b - s.zT))), 0.0))
        xb = x1 if sp["bow_x1"] is None else hwz - sp["bow_x1"]
        wg = lambda x: np.clip(1 - (x / xb) ** sp["bow_pow"], 0, 1)
        for j in range(0, 3 + o):
            P[:, j, 2] += bw * ew * wg(P[:, j, 0])
        for j in range(11 + o, P.shape[1]):
            P[:, j, 2] += bw * wg(P[:, j, 0])
        P[:, 9 + o, 2] += bw * wg(xk) * 0.5
        P[:, 10 + o, 2] += bw * wg(xk) * fr
        return P

    # ---- stations
    def stations(s):
        L, z, sp = s.lod, s.zones, s.sp
        c = [(s.zT + 0.0006, 9), (s.zN - 0.0006, 9)]
        zb = [z["zBT_f"], z["bonF"], z["cowl"], z["hdr_f"] + 0.03, z["hdr_r"], z["zTG"], z["zBT_r"], s.zf_b, s.zr_b,
              z["under_f"], z["under_r"], z["sg_rear"]]
        if L == 0:
            zb.append(z["cowl"] - sp["scuttle"])
        if sp["boot_glass"]:
            zb.append(z["rb"] + 0.04)
            if L == 0:
                zb.append(z["hdr_r"] - 0.05)
        else:
            zb += [z["rb"] + 0.03, z["hdr_r"] - 0.03, z["boot0"], z["boot1"]]
        for d in s.doors:
            if d["lr"] > 0:
                zb += [d["z0"], d["z1"]]
                if L == 0:
                    if d["rear"]:
                        zb += [d["z1"] - 0.035, d["z0"] + sp["rear_frame"]]
                    else:
                        zb += [d["z1"] - sp["sail"], d["z0"] + 0.035]
        zlast = min(d["z0"] for d in s.doors)
        if L == 0 and z["sg_rear"] < zlast - 0.05:
            zb.append(zlast - 0.04)
        ez = sp.get("extra_z", [])
        zb += list(ez(L) if callable(ez) else ez)
        c += [(v, 3) for v in zb if s.zT + 0.0006 < v < s.zN - 0.0006]
        na = {0: 11, 1: 7, 2: 4}[L]
        for a in s.axles:
            for k in range(na):
                c.append((a + s.ra * math.cos(math.pi * k / (na - 1)), (4 if L == 2 else 3) if k in (0, na - 1) else 2))
            if L == 0:
                c += [(a + s.ra + 0.012, 3), (a - s.ra - 0.012, 3)]
        top = sp["top"]
        for i in range(1, len(top) - 1):
            zv, cut = top[i][0], (top[i][2] if len(top[i]) > 2 else 0)
            c.append((zv, 2))
            if L == 0 and cut > 0.02:
                c += [(zv + 0.55 * min(cut, 0.48 * abs(top[i - 1][0] - zv)), 1.5), (zv - 0.55 * min(cut, 0.48 * abs(top[i + 1][0] - zv)), 1.5)]
        if L < 2:
            for p in sp["bot"][1:-1]:
                c.append((p[0], 1.2))
        c.sort()
        dmin = {0: 0.02, 1: 0.05, 2: 0.10}[L]
        hard = (sp["hard"] or 0.004) if L == 0 else 0.015
        out = []
        for zc, pr in c:
            if not out:
                out.append((zc, pr))
                continue
            zl, pl = out[-1]
            d = max(abs(zc - zl), 0.7 * abs(float(s.hi(zc) - s.hi(zl))), 0.5 * abs(float(s.lo(zc) - s.lo(zl))))
            if pr >= 3 and pl >= 3:
                if zc - zl > hard:
                    out.append((zc, pr))
                elif pr > pl:      # far model: the arch's own edge wins over a door edge right beside it
                    out[-1] = (zc, pr)
                continue
            if d < dmin:
                if pr > pl:
                    out[-1] = (zc, pr)
                continue
            out.append((zc, pr))
        out[0] = (s.zT + 0.0006, 9)
        out[-1] = (s.zN - 0.0006, 9)
        dzmax = {0: sp["dzmax"], 1: max(0.45, sp["dzmax"]), 2: 1.0}[L]
        zs = []
        for i, (zc, pr) in enumerate(out):
            if i > 0:
                gap = zc - out[i - 1][0]
                k = int(math.ceil(gap / dzmax))
                for j in range(1, k):
                    zs.append(out[i - 1][0] + gap * j / k)
            zs.append(zc)
        return np.array(zs)

    # ---- normals, uvs, ray casting
    def removed(s, i, j):
        kind = row_kind(s.rows[j], s.rows[j + 1])
        zm = 0.5 * (s.zs[i] + s.zs[i + 1])
        if s.lod == 2 and kind == "floor" and s.zones["under_r"] < zm < s.zones["under_f"]:
            return True    # the far model has no underside between the bumpers
        if s.sp["hole"] and s.sp["hole"](zm, kind):
            return True
        return kind in ("floor", "floorside") and s.in_arch(zm)

    def _normals(s):
        P = s.P
        nz, nr = P.shape[:2]
        N = np.zeros_like(P)
        s.QN = np.zeros((nz - 1, nr - 1, 3))
        for i in range(nz - 1):
            mid = np.array([0.0, 0.5 * (s.lo(s.zs[i]) + s.hi(s.zs[i])), min(max(0.5 * (s.zs[i] + s.zs[i + 1]), s.zT + 0.6), s.zN - 0.6)])
            for j in range(nr - 1):
                if s.removed(i, j):
                    continue
                a, b, c, d = P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]
                g = np.cross(c - a, d - b)
                if np.dot(g, (a + b + c + d) * 0.25 - mid) < 0:
                    g = -g
                L = np.linalg.norm(g)
                if L < 1e-12:
                    continue
                s.QN[i, j] = g
                for q in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    N[q] += g
        for j in range(nr):
            if abs(P[0, j, 0]) < 1e-9:
                N[:, j, 0] = 0
        L = np.linalg.norm(N, axis=2, keepdims=True)
        s.N = N / np.maximum(L, 1e-9)

    def vnorm(s, i, j, q):
        """Normal of grid vertex (i, j) as seen from quad q (+x half): with sp["sharp"], only the quads round
        the vertex that lie within that angle of q are averaged, so harder folds stay creases."""
        if s.sharp is None or q is None or s.rows[j] in s.sp["soft_rows"]:
            return s.N[i, j]
        ref = s.QN[q[0], q[1]]
        L = np.linalg.norm(ref)
        ov = s.Nov.get((i, j))
        if ov is not None and L > 1e-12 and np.dot(ov, ref) / L > 0.55:
            return ov
        if L < 1e-12:
            return s.N[i, j]
        ref = ref / L
        acc = np.zeros(3)
        nz, nr = s.P.shape[:2]
        hard = s.rows[j] in s.sp["hard_rows"]       # a pressed line: the two sides never share a normal
        for a in (i - 1, i):
            for b in (j - 1, j):
                if hard and b != q[1]:
                    continue
                if 0 <= a < nz - 1 and 0 <= b < nr - 1:
                    g = s.QN[a, b]
                    Lg = np.linalg.norm(g)
                    if Lg > 1e-12 and np.dot(g, ref) / Lg > s.sharp:
                        acc += g
        if abs(s.P[i, j, 0]) < 1e-9:
            acc[0] = 0.0
        La = np.linalg.norm(acc)
        return acc / La if La > 1e-9 else ref

    def recess_of(s, group):
        """(inset, depth, wall material, family) of a group of cells set into the surface, or None."""
        if "glass" in group:
            return (GLASS_SEAL, GLASS_IN, "rubber", group)
        return (s.sp["recess"] or {}).get(group)

    def _uvs(s):
        zs = np.linspace(s.zT, s.zN, 3000)
        w = np.hypot(np.gradient(zs), np.gradient(s.hi(zs)))
        cu = np.cumsum(w)
        cu = (cu - cu[0]) / (cu[-1] - cu[0])
        U = 0.02 + 0.96 * np.interp(s.zs, zs, cu)
        s.UV = np.zeros((len(s.zs), len(s.rows), 2))
        for j, r in enumerate(s.rows):
            s.UV[:, j, 0] = U
            s.UV[:, j, 1] = s.rowv[r]

    def _caps(s):
        """Fan triangles closing the blunt ends: [(apex, p, q, outward z sign)] for the +x half."""
        if s.sp["blunt"]:
            return []
        out = []
        P = s.P
        for i, sg in ((0, -1.0), (len(s.zs) - 1, 1.0)):
            a = np.array([0.0, 0.5 * (P[i, 0, 1] + P[i, -1, 1]), 0.5 * (P[i, 0, 2] + P[i, -1, 2])])
            for j in range(P.shape[1] - 1):
                out.append((a, P[i, j], P[i, j + 1], sg))
            if P[i, 0, 0] > 1e-6:
                out.append((a, P[i, 0] * np.array([-1, 1, 1]), P[i, 0], sg))
        return out

    def _bvh(s):
        P = s.P
        nz, nr = P.shape[:2]
        V, F = [], []
        for sx in (1, -1):
            base = len(V)
            V += [(p[0] * sx, p[1], p[2]) for p in P.reshape(-1, 3)]
            for i in range(nz - 1):
                for j in range(nr - 1):
                    if not s.removed(i, j):
                        F.append((base + i * nr + j, base + (i + 1) * nr + j, base + (i + 1) * nr + j + 1, base + i * nr + j + 1))
            for a, p, q, sg in s._caps():
                b = len(V)
                V += [(a[0] * sx, a[1], a[2]), (p[0] * sx, p[1], p[2]), (q[0] * sx, q[1], q[2])]
                F.append((b, b + 1, b + 2))
        for sh in s.sheets:
            if sh["end"] is None:
                continue
            Q = sh["P"]
            na, nb = Q.shape[:2]
            for sx in (1, -1):
                b = len(V)
                V += [(p[0] * sx, p[1], p[2]) for p in Q.reshape(-1, 3)]
                F += [(b + i * nb + j, b + (i + 1) * nb + j, b + (i + 1) * nb + j + 1, b + i * nb + j + 1) for i in range(na - 1) for j in range(nb - 1)]
        s.bvh = BVHTree.FromPolygons([Vector(v) for v in V], F)

    def proj(s, view, a, b, sx=1):
        """Ray-cast onto the body: 'front'/'rear' (x, y), 'side' (z, y) on side sx, 'top' (x, z). -> (p, n)"""
        if view == "front":
            o, d = (a, b, s.zN + 1.0), (0, 0, -1)
        elif view == "rear":
            o, d = (a, b, s.zT - 1.0), (0, 0, 1)
        elif view == "side":
            o, d = (sx * 3.0, b, a), (-sx, 0, 0)
        else:
            o, d = (a, 3.0, b), (0, -1, 0)
        loc, nrm, idx, dist = s.bvh.ray_cast(Vector(o), Vector(d))
        if loc is None:
            return None
        n = np.array(nrm)
        if np.dot(n, d) > 0:
            n = -n
        # smooth normal: blend towards the view direction a little so parts do not facet
        return np.array(loc), _nrm(n)

    def part(s, node):
        if s.lod > 0:
            node = "Body"
        if node not in s.parts:
            s.parts[node] = Part()
        return s.parts[node]

    # ---- panels
    def door_at(s, zm, sx):
        for d in s.doors:
            if d["lr"] * sx > 0 and d["z0"] < zm < d["z1"]:
                return d
        return None

    def classify(s, zm, kind, lowtag, sx):
        if s.sp["classify"]:
            return s.sp["classify"](s, zm, kind, lowtag, sx)
        return s.classify0(zm, kind, lowtag, sx)

    def classify0(s, zm, kind, lowtag, sx):
        z, sp = s.zones, s.sp
        bf, br = zm > z["zBT_f"], zm < z["zBT_r"]
        BF = ("Body", sp["bumper_mat"], "bumper_f")
        BR = ("Body", sp["bumper_mat"], "bumper_r")
        BODY = ("Body", "paint", "body")
        door = s.door_at(zm, sx)
        if kind in ("floor", "floorside"):
            if zm > z["under_f"]:
                return BF
            if zm < z["under_r"]:
                return BR
            if kind == "floorside" and any(abs(zm - a) < s.ra + 0.03 for a in s.axles):
                return BODY
            return ("Body", "trim_black", "body")
        if kind == "rocker":
            if zm > s.zf_b:
                return BF
            if zm < s.zr_b:
                return BR
            if s.in_arch(zm):
                return BODY
            return ("Body", sp["skirt_mat"], "body")
        if kind == "side":
            low = lowtag in ("s0", "s1")
            if bf or (zm > s.zf_b and low):
                return BF
            if br or (zm < s.zr_b and low):
                return BR
            if door and lowtag != "s0":
                return (door["node"], "paint", door["node"])
            return BODY
        if kind == "glass":
            if bf:
                return BF
            if br:
                return BR
            if door:
                n = door["node"]
                if s.lod == 0:
                    if not door["rear"]:
                        if zm > door["z1"] - sp["sail"]:
                            return (n, "trim_black", n)
                        if zm < door["z0"] + 0.035:
                            return (n, sp["frame_mat"], n)
                    elif zm > door["z1"] - 0.035 or zm < door["z0"] + sp["rear_frame"]:
                        return (n, sp["frame_mat"], n)
                return (n, "glass", n + ":glass")
            if s.four and s.doors[2]["z1"] < zm < s.doors[0]["z0"]:
                return ("Body", sp["pillar_mat"], "body")
            zlast = min(d["z0"] for d in s.doors)
            if z["sg_rear"] < zm < zlast - (0.04 if s.lod == 0 else 0.0):
                return ("Glass", "glass", "glass:q")
            return BODY
        if kind in ("rail", "toprail"):
            return BF if bf else BR if br else BODY
        if bf:
            return BF
        if br:
            return BR
        if zm > z["bonF"]:
            return BODY
        if zm > z["cowl"]:
            return ("Bonnet", "paint", "bonnet")
        if zm > z["cowl"] - sp["scuttle"] and s.lod == 0:
            return ("Body", "trim_black", "body")
        if zm > z["hdr_f"] + 0.03:
            return ("Glass", "glass", "glass:ws")
        if zm > z["hdr_r"]:
            return BODY
        if sp["boot_glass"]:
            if zm > z["zTG"]:
                if z["rb"] + 0.04 < zm < z["hdr_r"] - (0.05 if s.lod == 0 else 0.0):
                    return ("Boot", "glass", "Boot:glass")
                return ("Boot", "paint", "boot")
            return BODY
        if z["rb"] + 0.03 < zm < z["hdr_r"] - 0.03:
            return ("Glass", "glass", "glass:rs")
        if z["boot1"] < zm < z["boot0"]:
            return ("Boot", "paint", "boot")
        return BODY

    def build_shell(s):
        zs, R = s.zs, s.rows
        nz, nr = len(zs), len(R)
        # s.borders: ((u,v),(u,v), is_glass) panel borders in the paint atlas, for the shut lines in the AO
        for sx in (1, -1):
            m = np.array([sx, 1, 1.0])
            P, N = s.P * m, s.N * m
            cls = [[None] * (nr - 1) for _ in range(nz - 1)]
            for i in range(nz - 1):
                zm = 0.5 * (zs[i] + zs[i + 1])
                for j in range(nr - 1):
                    if not s.removed(i, j):
                        cls[i][j] = s.classify(zm, row_kind(R[j], R[j + 1]), R[j], sx)
            cache = {}

            def adj(i, j):
                return [(a, b) for a in (i - 1, i) for b in (j - 1, j) if 0 <= a < nz - 1 and 0 <= b < nr - 1 and cls[a][b]]

            def fam(group):
                r = s.recess_of(group)
                return r[3] if r else group

            def soft(group):      # a recess pressed into its own panel: no shut line round it
                return group in (s.sp["recess"] or {})

            split = s.sp.get("centre_split") or ()

            def vert(node, group, i, j, q=None):
                nq = s.vnorm(i, j, q) * m
                key = (group, i, j) if s.lod == 0 else (i, j)
                if s.sharp is not None:
                    key = key + tuple(np.round(nq, 3))
                if key in cache:
                    return cache[key]
                p = P[i, j].copy()
                if s.lod == 0:
                    ad = adj(i, j)
                    rc = s.recess_of(group)
                    if abs(p[0]) < 1e-9 and group in split:
                        p[0] += sx * GAP * 0.5
                    if len({fam(cls[a][b][2]) for a, b in ad if rc or not soft(cls[a][b][2])} | {fam(group)}) > 1:
                        cs = [P[a:a + 2, b:b + 2].reshape(4, 3).mean(0) for a, b in ad if fam(cls[a][b][2]) == fam(group)]
                        d = np.mean(cs, 0) - p
                        L = np.linalg.norm(d)
                        if abs(p[0]) < 1e-6:
                            d[0] = 0.0
                        L = np.linalg.norm(d)
                        own = [q_ for q_ in ad if fam(cls[q_[0]][q_[1]][2]) == fam(group)]
                        if rc and soft(group) and len(own) == 1:   # a pressed panel's corner moves in square, so its edges stay straight
                            a, b = own[0]
                            for w in (P[2 * a + 1 - i, j] - p, P[i, 2 * b + 1 - j] - p):
                                p += _nrm(w) * min(rc[0], 0.35 * np.linalg.norm(w))
                        elif L > 1e-6:
                            p += d / L * min(rc[0] if rc else GAP * 0.5, 0.35 * L)
                    if rc:
                        p -= N[i, j] * rc[1]
                idx = s.part(node).vert(p, nq, tuple(s.UV[i, j]))
                cache[key] = idx
                return idx

            for i in range(nz - 1):
                for j in range(nr - 1):
                    c = cls[i][j]
                    if c is None:
                        continue
                    ids = [vert(c[0], c[2], a, b, (i, j)) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                    s.part(c[0]).face(ids, c[1])
            # shut lines: both panels turn their edges in; glass gets its rubber seal
            edges = []
            for i in range(nz - 1):
                for j in range(1, nr - 1):
                    edges.append(((i, j), (i + 1, j), (i, j - 1), (i, j)))
            for i in range(1, nz - 1):
                for j in range(nr - 1):
                    edges.append(((i, j), (i, j + 1), (i - 1, j), (i, j)))
            for A, B, q1, q2 in edges:
                c1, c2 = cls[q1[0]][q1[1]], cls[q2[0]][q2[1]]
                if c1 is None or c2 is None or c1[2] == c2[2] or fam(c1[2]) == fam(c2[2]):
                    continue
                sf = soft(c1[2]) or soft(c2[2])
                if sx == 1 and not sf:
                    s.borders.append((tuple(s.UV[A]), tuple(s.UV[B]), "glass" in c1[2] or "glass" in c2[2]))
                elif sx == 1:
                    s.borders.append((tuple(s.UV[A]), tuple(s.UV[B]), True))
                if s.lod > 0:
                    continue
                if A[0] == B[0] and min(zs[A[0]] - zs[A[0] - 1], zs[A[0] + 1] - zs[A[0]]) < 0.006 and not sf:
                    continue   # no turned-in edge where the stations pile up at the corners of the nose and tail
                for (node, mat, group), q in ((c1, q1), (c2, q2)):
                    if sf and not soft(group):
                        continue
                    pt = s.part(node)
                    a, b = vert(node, group, A[0], A[1], q), vert(node, group, B[0], B[1], q)
                    pa, pb = pt.v[a], pt.v[b]
                    qc = P[q[0]:q[0] + 2, q[1]:q[1] + 2].reshape(4, 3).mean(0)
                    rc = s.recess_of(group)
                    if rc and rc[1] > 0.012:
                        pt.flat([pa, pb, P[B], P[A]], rc[2], qc - (P[A] + P[B]) * 0.5)
                    elif rc:
                        ids = [a, b, pt.vert(P[B], N[B]), pt.vert(P[A], N[A])]
                        pt.face(ids, rc[2], N[A] + N[B])
                    else:
                        dep = 0.045 if node.startswith("Door") else FLANGE
                        uv = DARK if mat == "paint" else WHITE
                        ids = [pt.vert(pa, N[A], uv), pt.vert(pb, N[B], uv), pt.vert(pb - N[B] * dep, N[B], uv),
                               pt.vert(pa - N[A] * dep, N[A], uv)]
                        pt.face(ids, mat, (pa + pb) * 0.5 - qc)
            bm = s.sp["bumper_mat"]
            for a, p, q, sg in s._caps():
                s.part("Body").flat([a * m, p * m, q * m], bm, (0, 0, sg), tuple(s.UV[0 if sg < 0 else -1, len(R) // 2]))
        s.wells()

    def wells(s):
        """Wheel-arch liners: a dark half drum from each arch lip into the body."""
        j = s.rows.index("s0")
        pt = s.part("Body")
        for sx in (1, -1):
            for a in s.axles:
                ii = [i for i in range(len(s.zs)) if abs(s.zs[i] - a) <= s.ra + 1e-6]
                xin = sx * (s.g.hw - s.sp["well"])
                ctr = np.array([xin, s.g.wr, a])
                outer, inner = [], []
                for i in ii:
                    p = s.P[i, j] * np.array([sx, 1, 1.0])
                    n = _nrm(np.array([0, s.g.wr - p[1], a - p[2]]))
                    outer.append(pt.vert(p, n))
                    inner.append(pt.vert((xin, p[1], p[2]), n))
                cc = pt.vert(ctr, (sx, 0, 0))
                wall = [pt.vert(pt.v[k], (sx, 0, 0)) for k in inner]
                for k in range(len(ii) - 1):
                    pt.face([outer[k], outer[k + 1], inner[k + 1], inner[k]], "trim_black")
                    pt.face([cc, wall[k], wall[k + 1]], "trim_black", (sx, 0, 0))
                # below axle height: the ends of the drum and its back wall go down to the floor
                for i in (ii[0], ii[-1]):
                    p = s.P[i, j] * np.array([sx, 1, 1.0])
                    yl = float(s.lo(s.zs[i])) + 0.01
                    pt.flat([p, (xin, p[1], p[2]), (xin, yl, p[2]), (p[0], yl, p[2])], "trim_black", (0, 0, a - p[2]))
                z0_, z1_ = s.P[ii[0], j, 2], s.P[ii[-1], j, 2]
                yl = float(s.lo(a)) + 0.01
                pt.flat([(xin, s.g.wr, z0_), (xin, s.g.wr, z1_), (xin, yl, z1_), (xin, yl, z0_)], "trim_black", (sx, 0, 0))

    # ---- parts laid on the surface
    def patch(s, node, mat, view, top, bot, n=4, m=1, off=0.004, both=True, bezel=None, cell=None, sx=1, uv=WHITE,
              wall=False):
        """A patch between two polylines (view-plane coordinates), ray-cast onto the body and raised `off`.
        bezel=(material, width as a fraction of the patch, height): a raised rim round a recessed field.
        cell(u, v) -> (node, material) picks the field's material by place (light clusters)."""
        if s.lod == 2:
            n, m = 1, 1
        elif s.lod == 1:
            n, m = max(1, (n + 1) // 2), 1
        us = list(np.linspace(0, 1, n + 1))
        vs = list(np.linspace(0, 1, m + 1))
        hb = None
        if bezel and s.lod == 0:
            bm, bw, hb = bezel
            bwv = min(0.45, bw * (np.linalg.norm(np.array(top[0]) - np.array(top[-1])) + 1e-6)
                      / (np.linalg.norm(np.array(top[0]) - np.array(bot[0])) + 1e-6))
            us = [0.0] + [bw + (1 - 2 * bw) * u for u in us] + [1.0]
            vs = [0.0] + [bwv + (1 - 2 * bwv) * v for v in vs] + [1.0]
        if s.lod > 0:
            off = max(off, 0.006) * (1.5 if s.lod == 1 else 2.5)
        for sd in ((1, -1) if both else (sx,)):
            G, NN, H = {}, {}, {}
            last = None
            for iu, u in enumerate(us):
                a, b = poly_at(top, u), poly_at(bot, u)
                for iv, v in enumerate(vs):
                    q = a + (b - a) * v
                    hit = s.proj(view, q[0] * (sd if view != "side" else 1), q[1], sd)
                    if hit is None:
                        hit = last
                    if hit is None:
                        continue
                    last = hit
                    edge = hb is not None and (iu in (0, len(us) - 1) or iv in (0, len(vs) - 1))
                    G[iu, iv] = hit[0] + hit[1] * (hb if edge else off)
                    NN[iu, iv] = hit[1]
                    H[iu, iv] = hit[0]
            for iu in range(len(us) - 1):
                for iv in range(len(vs) - 1):
                    ks = [(iu, iv), (iu + 1, iv), (iu + 1, iv + 1), (iu, iv + 1)]
                    if any(k not in G for k in ks):
                        continue
                    rim = hb is not None and (iu in (0, len(us) - 2) or iv in (0, len(vs) - 2))
                    nd, mt = node, mat
                    if rim:
                        mt = bezel[0]
                    elif cell:
                        nd, mt = cell(0.5 * (us[iu] + us[iu + 1]), 0.5 * (vs[iv] + vs[iv + 1]))
                    pt = s.part(nd)
                    pt.face([pt.vert(G[k], NN[k], uv) for k in ks], mt)
            if (hb is not None or wall) and s.lod == 0:
                loop = [(i, 0) for i in range(len(us))] + [(len(us) - 1, j) for j in range(1, len(vs))] + \
                       [(i, len(vs) - 1) for i in range(len(us) - 2, -1, -1)] + [(0, j) for j in range(len(vs) - 2, 0, -1)]
                pt = s.part(node)
                cen = np.mean([G[k] for k in loop if k in G], 0)
                for a, b in zip(loop, loop[1:] + loop[:1]):
                    if a not in G or b not in G:
                        continue
                    wm = bezel[0] if bezel else mat
                    pt.flat([G[a], G[b], H[b] - NN[b] * 0.004, H[a] - NN[a] * 0.004], wm, (G[a] + G[b]) * 0.5 - cen, uv)

    def rect(s, node, mat, view, cx, cy, w, h, **kw):
        s.patch(node, mat, view, [(cx - w / 2, cy + h / 2), (cx + w / 2, cy + h / 2)],
                [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2)], **kw)

    def side_strip(s, mat, y, h, z0, z1, off=0.006, n_per_m=5):
        """A strip along both sides (rub strip, sill trim): split at the door edges so each piece rides on
        the node under it."""
        if s.lod == 2:
            return
        for sx in (1, -1):
            cuts = sorted({z0, z1} | {v for d in s.doors if d["lr"] * sx > 0 for v in (d["z0"] + 0.004, d["z0"] - 0.004, d["z1"] - 0.004, d["z1"] + 0.004) if z0 < v < z1})
            for a, b in zip(cuts[:-1], cuts[1:]):
                if b - a < 0.02:
                    continue
                d = s.door_at(0.5 * (a + b), sx)
                yy = (lambda z: y(z)) if callable(y) else (lambda z: y)
                n = max(1, int((b - a) * n_per_m))
                zz = np.linspace(a, b, n + 1)
                s.patch(d["node"] if d else "Body", mat, "side", [(z, yy(z) + h / 2) for z in zz], [(z, yy(z) - h / 2) for z in zz],
                        n=n, m=1, off=off, both=False, sx=sx, wall=True)

    # ---- standard fittings
    def mirrors(s, mat="paint", y_up=0.05, rad=(0.085, 0.058, 0.05)):
        if s.lod == 2:
            return
        for d in s.doors:
            if d["rear"]:
                continue
            sx = 1 if d["lr"] > 0 else -1
            z = d["z1"] - s.sp["sail"] * 0.55
            y = s.ys_at(z) + y_up
            hit = s.proj("side", z, y, sx)
            if hit is None:
                continue
            p = hit[0]
            pt = s.part(d["node"])
            c = p + np.array([sx * 0.115, 0.025, -0.01])
            if s.lod == 0:
                pt.beam(p - np.array([sx * 0.01, 0, 0]), c - np.array([sx * 0.03, 0.02, 0]), 0.05, 0.035, "trim_black")
                pt.blob(c, rad, mat, segs=8, rings=4, flat_axis=(2, -1, 0.35))
                pt.flat([c + np.array([dx, dy, -0.019]) for dx, dy in ((-0.8 * rad[0], -0.7 * rad[1]), (0.8 * rad[0], -0.7 * rad[1]), (0.8 * rad[0], 0.7 * rad[1]), (-0.8 * rad[0], 0.7 * rad[1]))],
                        "chrome", (0, 0, -1))
            else:
                pt.box(c - np.array([sx * 0.02, 0, 0]), (0.2, 0.1, 0.07), mat)

    def handles(s, mat="trim_black", dy=-0.085, flush=False):
        if s.lod != 0:
            return
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            z = d["z0"] + 0.14
            y = s.ys_at(z) + dy
            hit = s.proj("side", z, y, sx)
            if hit is None:
                continue
            s.rect(d["node"], "trim_black", "side", z, y, 0.15, 0.05, n=1, m=1, off=0.002, both=False, sx=sx)
            if not flush:
                s.part(d["node"]).box(hit[0] + hit[1] * 0.009 + np.array([0, 0.008, 0]), (0.012, 0.02, 0.12), mat)

    def wipers(s, rear=True, park=1):
        if s.lod != 0:
            return
        z, sp = s.zones, s.sp
        pt = s.part("Body")
        zc = z["cowl"] - sp["scuttle"] * 0.5
        for x0, ln in ((-0.30 * park, 0.52), (0.28 * park, 0.46)):
            piv = s.proj("top", x0, zc + float(s.bow(zc)) * 0.8)
            a = s.proj("top", x0 + 0.06 * park, zc - 0.075)
            b = s.proj("top", x0 + (0.06 + ln) * park, zc - 0.095)
            if piv is None or a is None or b is None:
                continue
            up = a[1]
            pa, pb = a[0] + up * 0.022, b[0] + b[1] * 0.022
            mid = pa + (pb - pa) * 0.45
            pt.beam(piv[0] + piv[1] * 0.02, mid + up * 0.008, 0.018, 0.012, "trim_black", up)
            pt.beam(pa, pb, 0.02, 0.014, "rubber", up)
        if rear and sp["boot_glass"]:
            zr = z["rb"] + 0.07
            piv = s.proj("top", 0.0, zr + float(s.bow(zr)))
            b = s.proj("top", 0.36, zr + 0.03 + float(s.bow(zr)) * 0.6)
            if piv is not None and b is not None:
                bp = s.part("Boot")
                bp.beam(piv[0] + piv[1] * 0.02, b[0] + b[1] * 0.02, 0.02, 0.014, "trim_black", piv[1])
                bp.box(piv[0] + piv[1] * 0.012, (0.05, 0.03, 0.05), "trim_black")

    def plates(s, yf, yr):
        for node, view, y, mat in (("Plate_F", "front", yf, "plate_f"), ("Plate_R", "rear", yr, "plate_r")):
            hit = s.proj(view, 0.0, y)
            if hit is None:
                continue
            f = _nrm(np.array([0.0, hit[1][1] * 0.6, hit[1][2]]))
            r = np.array([1.0, 0, 0])
            u = _nrm(np.cross(f, r)) * (1 if view == "front" else -1)
            hits = [s.proj(view, 0.22, y + dy) for dy in (-0.05, 0.05)] + [hit]
            zz = [h[0][2] for h in hits if h is not None]
            zf = max(zz) if view == "front" else min(zz)
            c = np.array([0.0, y, zf]) + f * 0.012
            if s.lod == 0:
                s.origins[node] = c
                s.part(node).obox(c, (r, u, f), (0.52, 0.112, 0.012), mat)
                s.part(node).obox(c - f * 0.008, (r, u, f), (0.55, 0.14, 0.012), "trim_black")
            else:
                s.part("Body").flat([c + r * a * 0.26 + u * b * 0.056 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], mat, f)

    def exhaust(s, tips=1, r=0.03, twin=False, y=None, dx=0.0):
        if s.lod == 2:
            return
        e = s.g.exhaust()
        if y is not None:
            e[1] = y
        e[0] += dx
        hz = [h[0][2] for h in (s.proj("rear", e[0], yy) for yy in np.linspace(e[1] + 0.04, e[1] + 0.45, 12)) if h is not None]
        zt = (min(hz) + 0.025) if hz else e[2]
        pt = s.part("Exhaust")
        s.tip = np.array([e[0], e[1], zt])
        xs = [e[0]] + ([-e[0]] if tips >= 2 else [])
        for x in xs:
            for k in range(2 if twin else 1):
                xx = x + (k * 2.3 * r * (1 if x > 0 else -1) if twin else 0) * -1
                a, b = np.array([xx, e[1], zt + 0.32]), np.array([xx, e[1], zt])
                segs = 10 if s.lod == 0 else 6
                pt.cyl(a, b, r * 0.9, segs, "chrome", r2=r)
                if s.lod == 0:
                    pt.cyl(b + np.array([0, 0, 0.05]), b, r * 0.45, segs, "trim_black", r2=r * 0.86, cap_a="trim_black")

    def interior(s, seats=4, rear_z=None, wheel_side=-1, rear_low=False):
        """A dark cabin: floor, bulkheads, dashboard, steering wheel (right-hand drive), seats, headlining and
        door cards, so open doors and clear glass show an inside."""
        if s.lod != 0:
            return
        g, z, sp = s.g, s.zones, s.sp
        pt = s.part("Interior")
        M = "interior"
        hip = g.seat(-1.0)
        lo_mid = float(s.lo(0.0))
        fl = max(lo_mid + 0.035, min(g.sill_y + 0.08, hip[1] - 0.15))
        zf = z["cowl"] - 0.02
        hipr = g.seat(-1.0, True)
        if rear_z is None:
            rear_z = (hipr[2] - 0.36) if seats >= 4 else hip[2] - 0.42
        zr = rear_z
        wf, wr_ = float(s.hwz(zf)) - 0.07, float(s.hwz(zr)) - 0.07
        yb_f, yb_r = s.ys_at(zf) - 0.03, s.ys_at(zr) - 0.03
        up, inx = (0, 1, 0), None
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wr_, fl, zr), (-wr_, fl, zr)], M, up)
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wf, yb_f, zf), (-wf, yb_f, zf)], M, (0, 0, -1))
        pt.flat([(-wr_, fl, zr), (wr_, fl, zr), (wr_, yb_r, zr), (-wr_, yb_r, zr)], M, (0, 0, 1))
        # parcel shelf / engine deck behind the cabin up to the back glass
        zsh = z["rb"] + 0.02
        if zsh < zr - 0.05 and sp["head_z0"] is None:
            ws = float(s.hwz(zsh)) - 0.1
            pt.flat([(-wr_, yb_r, zr), (wr_, yb_r, zr), (ws, s.ys_at(zsh) - 0.04, zsh), (-ws, s.ys_at(zsh) - 0.04, zsh)], M, up)
        # side walls wherever there is no door
        spans = []
        cur = zf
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
        # dashboard, binnacle, steering wheel
        yd = yb_f + 0.01
        pt.box((0, yd - 0.13, zf - 0.17), (2 * wf - 0.02, 0.26, 0.34), M, skip=((1, -1), (2, 1)))
        sxw = wheel_side
        xw = sxw * abs(hip[0])
        pt.box((xw, yd + 0.035, zf - 0.2), (0.34, 0.07, 0.2), M, skip=((1, -1),))
        ax = _nrm(np.array([0, 0.42, -0.9]))
        wc = np.array([xw, yd - 0.03, zf - 0.46])
        rr = _nrm(np.cross(ax, (1, 0, 0)))
        R, r = 0.175, 0.016
        ring = []
        for k in range(12):
            t = 2 * math.pi * k / 12
            d = np.array([1, 0, 0]) * math.cos(t) + rr * math.sin(t)
            ring.append([pt.vert(wc + d * (R + r * c1) + ax * r * c2, _nrm(d * c1 + ax * c2)) for c1, c2 in ((1, 0), (0, 1), (-1, 0), (0, -1))])
        for k in range(12):
            for q in range(4):
                pt.face([ring[k][q], ring[k][(q + 1) % 4], ring[(k + 1) % 12][(q + 1) % 4], ring[(k + 1) % 12][q]], M)
        pt.beam(wc - ax * 0.02, wc - ax * 0.3, 0.05, 0.05, M)
        pt.beam(wc - np.array([R, 0, 0]) - ax * 0.01, wc + np.array([R, 0, 0]) - ax * 0.01, 0.03, 0.02, M, ax)
        # seats
        def seat(h, w=0.47, low=False):
            pt.box((h[0], (fl + h[1] - 0.08) * 0.5, h[2] + 0.1), (w, h[1] - 0.08 - fl, 0.5), M, skip=((1, -1),))
            b = _nrm(np.array([0, 1, -0.3]))
            if low:
                pt.obox(np.array([h[0], h[1] + 0.12, h[2] - 0.17]), ((1, 0, 0), b, np.cross((1, 0, 0), b)), (w - 0.03, 0.4, 0.1), M)
                return
            pt.obox(np.array([h[0], h[1] + 0.22, h[2] - 0.2]), ((1, 0, 0), b, np.cross((1, 0, 0), b)), (w - 0.03, 0.6, 0.1), M)
            pt.obox(np.array([h[0], h[1] + 0.6, h[2] - 0.31]), ((1, 0, 0), b, np.cross((1, 0, 0), b)), (0.25, 0.16, 0.085), M)
        seat(g.seat(-1.0))
        seat(g.seat(1.0))
        if seats >= 4:
            for lr in (-1.0, 1.0):
                h = g.seat(lr, True)
                h[2] = max(h[2], zr + 0.34)
                h[0] = lr * min(abs(h[0]), wr_ - 0.27)
                seat(h, 0.52, rear_low)
        # headlining and the insides of the pillars
        cand = sorted({z["cowl"] - sp["scuttle"], z["hdr_f"] + 0.03, 0.5 * (z["hdr_f"] + z["hdr_r"]), z["hdr_r"],
                       z["rb"] + 0.04, min(d["z0"] for d in s.doors), z["sg_rear"]} | {d["z1"] for d in s.doors})
        cand = [c for c in cand if max(z["rb"] + 0.03, sp["head_z0"] or -99) < c < z["cowl"]]
        tags = ["sh", "g2", "k", "t1", "t2", "c1"]
        cols = [s.ALL.index(t) for t in tags]
        P = s.rings(np.array(cand))[:, cols, :]
        for sx in (1, -1):
            for i in range(len(cand) - 1):
                zm = 0.5 * (cand[i] + cand[i + 1])
                for j in range(len(tags) - 1):
                    c = s.classify(zm, row_kind(tags[j], tags[j + 1]), tags[j], sx)
                    if c[1] == "glass" or c[0] not in ("Body", "Boot") or c[2] in ("bumper_f", "bumper_r"):
                        continue
                    q = [P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]]
                    cen = np.array([0, hip[1] + 0.2, zm])
                    q = [p * np.array([sx, 1, 1.0]) for p in q]
                    q = [p + _nrm(cen - p) * 0.02 for p in q]
                    pt.flat(q, M, cen - (q[0] + q[2]) * 0.5)
        # door cards
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            zz = [d["z0"] + 0.012, 0.5 * (d["z0"] + d["z1"]), d["z1"] - 0.012]
            Pd = s.rings(np.array(zz))[:, [s.ALL.index("s1"), s.ALL.index("sh")], :] * np.array([sx, 1, 1.0])
            dp = s.part(d["node"])
            for i in range(2):
                q = [Pd[i, 0], Pd[i + 1, 0], Pd[i + 1, 1], Pd[i, 1]]
                q = [p - np.array([sx * 0.05, 0, 0]) for p in q]
                dp.flat(q, M, (-sx, 0, 0))

    # ==================================================================== set C: sheets
    # A sheet is a free grid P[i][j] (the +x half, mirrored) with its own cells, recesses, shut lines and its own
    # rectangle of the paint atlas. The nose and tail are sheets that close the shell's blunt end rings.

    def ring_end(s, front):
        i = -1 if front else 0
        P = s.P[i]
        a, b = s.rows.index("f2"), s.rows.index("k")
        side, top = P[a:b + 1], P[b:][::-1]
        z = float(s.zs[i])
        return dict(front=front, sg=1.0 if front else -1.0, z=z, sy=np.maximum.accumulate(side[:, 1] + np.arange(len(side)) * 1e-6),
                    sx=side[:, 0], tx=top[:, 0], ty=top[:, 1], lo=float(P[0, 1]), bw=float(s.bow(z)),
                    xb=float(s.hwz(z)) - 0.10, hi=float(P[-1, 1]))

    def end_sheet(s, front, xl, yl, bulge, cells, uv, corner=0.08, warp=None, recess=None):
        """Nose or tail. xl: x lines [(value or ("e", d from the edge), highest LOD that keeps it)]; yl: the same
        bottom to top, ("t", d) below the top edge. bulge(y, x) metres ahead of the ring; cells(x, y, d, t, sx)
        -> (node, material, group), d and t the distances from the side and top edges."""
        e = s.ring_end(front)
        e.update(bulge=bulge, corner=corner, warp=warp)
        s.ends = getattr(s, "ends", {})
        s.ends[front] = e
        xs = [v for v, l in xl if l >= s.lod]
        ys = [v for v, l in yl if l >= s.lod]
        na, nb = len(xs) + 2, len(ys) + 2
        P = np.zeros((na, nb, 3))
        M = np.zeros((na, nb, 4))
        edge = lambda y: float(np.interp(y, e["sy"], e["sx"]))
        top = lambda x: float(np.interp(x, e["tx"], e["ty"]))
        yk, xk = float(e["sy"][-1]), float(e["sx"][-1])
        for j in range(nb):
            for i in range(na):
                if j == 0:
                    y0 = e["lo"]
                elif j < nb - 1:
                    v = ys[j - 1]
                    y0 = (yk - v[1]) if isinstance(v, tuple) else float(s.P[-1 if front else 0][s.rows.index(v), 1]) if isinstance(v, str) else v
                else:
                    y0 = yk
                xe = edge(y0)
                if i == 0:
                    x = 0.0
                elif i < na - 1:
                    v = xs[i - 1]
                    x = (xe - v[1]) if isinstance(v, tuple) else v
                    x = min(x, xe - 0.012 * (na - 1 - i))
                else:
                    x = xe
                y = y0
                if j == nb - 1:
                    y = top(x)
                elif j > 0 and isinstance(ys[j - 1], tuple):
                    y = top(min(x, xk)) - ys[j - 1][1]
                M[i, j] = (x, y, xe - x, top(min(x, xk)) - y)
                if warp and 0 < j < nb - 1 and i < na - 1:
                    x, y = warp(x, y, xe)
                if j in (0, nb - 1) or i == na - 1:
                    z = e["z"] + e["bw"] * float(np.clip(1 - (x / e["xb"]) ** s.sp["bow_pow"], 0, 1))
                else:
                    z = s.end_z(front, x, y)
                P[i, j] = (x, y, z)

        def cls(i, j, sx):
            m = M[i:i + 2, j:j + 2].reshape(4, 4).mean(0)
            return cells(m[0], m[1], m[2], m[3], sx)
        s.add_sheet(P, cls, (0, 0, e["sg"]), uv, lambda p: (p[0] / s.g.hw, (p[1] - e["lo"]) / (e["hi"] - e["lo"])), recess, front)

    def end_z(s, front, x, y):
        """z of the nose or tail surface at (x, y)."""
        e = s.ends[front]
        a = abs(x)
        xe = float(np.interp(y, e["sy"], e["sx"]))
        t = np.clip((a - (xe - e["corner"])) / e["corner"], 0, 1)
        return e["z"] + e["bw"] * float(np.clip(1 - (a / e["xb"]) ** s.sp["bow_pow"], 0, 1)) + e["sg"] * e["bulge"](y, a) * math.sqrt(1 - t * t)

    def add_sheet(s, P, cls, ref, uv, uvf, recess=None, end=None, mirror=True):
        ref = _nrm(np.array(ref, float))
        na, nb = P.shape[:2]
        QN = np.zeros((na - 1, nb - 1, 3))
        for i in range(na - 1):
            for j in range(nb - 1):
                QN[i, j] = np.cross(P[i + 1, j + 1] - P[i, j], P[i, j + 1] - P[i + 1, j])
        if np.sum(QN @ ref) < 0:
            QN = -QN
        N = np.zeros_like(P)
        for i in range(na - 1):
            for j in range(nb - 1):
                for q in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    N[q] += QN[i, j]
        if mirror:
            N[np.abs(P[..., 0]) < 1e-9, 0] = 0
        N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        UV = np.full((na, nb, 2), 0.02)
        if uv:
            for i in range(na):
                for j in range(nb):
                    a, b = uvf(P[i, j])
                    UV[i, j] = (uv[0] + (uv[2] - uv[0]) * a, uv[1] + (uv[3] - uv[1]) * b)
        s.sheets.append(dict(P=P, N=N, QN=QN, UV=UV, uv=uv, cls=cls, ref=ref, rec=recess or {}, end=end, mirror=mirror, Nov={}))

    def weld(s):
        """Shared normals where a nose or tail sheet meets the shell's end ring, so the corner shades round."""
        def lerp_n(p, pts, nn):
            best = (1e9, None)
            for k in range(len(pts) - 1):
                d = pts[k + 1] - pts[k]
                t = np.clip(np.dot(p - pts[k], d) / max(np.dot(d, d), 1e-12), 0, 1)
                D = np.linalg.norm(p - pts[k] - d * t)
                if D < best[0]:
                    best = (D, nn[k] + (nn[k + 1] - nn[k]) * t)
            return best
        for sh in s.sheets:
            if sh["end"] is None:
                continue
            i = len(s.zs) - 1 if sh["end"] else 0
            na, nb = sh["P"].shape[:2]
            loop = [(k, 0) for k in range(na)] + [(na - 1, k) for k in range(1, nb)] + [(k, nb - 1) for k in range(na - 2, -1, -1)]
            sp_, sn = [sh["P"][q] for q in loop], [sh["N"][q] for q in loop]
            rp, rn = list(s.P[i]), list(s.N[i])
            for j in range(len(rp)):
                D, n = lerp_n(rp[j], sp_, sn)
                if D < 0.02 and np.dot(_nrm(n), rn[j]) > 0.1:
                    s.Nov[i, j] = _nrm(_nrm(n) + rn[j])
            for q, p, n0 in zip(loop, sp_, sn):
                D, n = lerp_n(p, rp, rn)
                if D < 0.02 and np.dot(_nrm(n), n0) > 0.1:
                    sh["Nov"][q] = _nrm(_nrm(n) + n0)

    def build_sheets(s):
        for sh in s.sheets:
            s._build_sheet(sh)
        s._bvh()

    def stitch(s, tol=0.001):
        """Fills the slivers between the shell's end rings and the nose and tail sheets, which have their points in
        different places along the same outline. -> (triangles added, widest gap in metres)"""
        added, worst = 0, 0.0
        for sh in s.sheets:
            if sh["end"] is None:
                continue
            R, Q, UV = s.P[-1 if sh["end"] else 0], sh["P"], sh["UV"]
            na, nb = Q.shape[:2]
            f2, k = s.rows.index("f2"), s.rows.index("k")
            runs = (([R[j] for j in range(f2, k + 1)], [(na - 1, j) for j in range(nb)], 1, lambda e: (na - 2, e)),
                    ([R[j] for j in range(len(R) - 1, k - 1, -1)], [(i, nb - 1) for i in range(na)], 0, lambda e: (e, nb - 2)),
                    ([R[j] for j in range(0, f2 + 1)], [(i, 0) for i in range(na)], 0, lambda e: (e, 0)))
            for ring, ids, ax, cell in runs:
                ring = np.array(ring)
                sheet, uv = np.array([Q[q] for q in ids]), np.array([UV[q] for q in ids])
                tr = np.maximum.accumulate(ring[:, ax] + np.arange(len(ring)) * 1e-7)
                ts = np.maximum.accumulate(sheet[:, ax] + np.arange(len(sheet)) * 1e-7)
                tt = np.unique(np.concatenate([tr, ts]))
                tt = tt[(tt >= max(tr[0], ts[0])) & (tt <= min(tr[-1], ts[-1]))]
                A = np.stack([np.interp(tt, tr, ring[:, c]) for c in range(3)], 1)
                B = np.stack([np.interp(tt, ts, sheet[:, c]) for c in range(3)], 1)
                U = np.stack([np.interp(tt, ts, uv[:, c]) for c in range(2)], 1)
                D = np.linalg.norm(A - B, axis=1)
                worst = max(worst, float(D.max()))
                for e in range(len(tt) - 1):
                    if max(D[e], D[e + 1]) < tol:
                        continue
                    ci = cell(int(np.clip(np.searchsorted(ts, (tt[e] + tt[e + 1]) / 2) - 1, 0, len(ts) - 2)))
                    for sx in (1, -1):
                        c = sh["cls"](ci[0], ci[1], sx)
                        m = np.array([sx, 1, 1.0])
                        out = sh["N"][ci] * m
                        for tri, ii in (((A[e], A[e + 1], B[e + 1]), (e, e + 1, e + 1)), ((A[e], B[e + 1], B[e]), (e, e + 1, e))):
                            if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) < 1e-7:
                                continue
                            pt = s.part(c[0])
                            pt.face([pt.vert(p * m, out, tuple(U[w])) for p, w in zip(tri, ii)], c[1], out)
                            added += 1
        return added, worst

    def _build_sheet(s, sh):
        P0, N0, QN0, UV, rec = sh["P"], sh["N"], sh["QN"], sh["UV"], sh["rec"]
        na, nb = P0.shape[:2]
        cs = s.sharp if s.sharp is not None else 0.9
        split = s.sp.get("centre_split") or ()
        for sx in ((1, -1) if sh["mirror"] else (1,)):
            m = np.array([sx, 1, 1.0])
            P, N, QN, ref = P0 * m, N0 * m, QN0 * m, sh["ref"] * m
            cls = [[sh["cls"](i, j, sx) if np.linalg.norm(QN0[i, j]) > 1e-9 else None for j in range(nb - 1)] for i in range(na - 1)]
            cache = {}

            def rc(g):
                return (GLASS_SEAL, GLASS_IN, "rubber") if "glass" in g else rec.get(g)

            def around(i, j):
                return [(a, b) for a in (i - 1, i) for b in (j - 1, j) if 0 <= a < na - 1 and 0 <= b < nb - 1 and cls[a][b]]

            def nrm(i, j, q):
                r = _nrm(QN[q])
                ov = sh["Nov"].get((i, j))
                if ov is not None and np.dot(ov * m, r) > 0.55:
                    return ov * m
                acc = np.zeros(3)
                for a, b in around(i, j):
                    if np.dot(_nrm(QN[a, b]), r) > cs:
                        acc += QN[a, b]
                if sh["mirror"] and abs(P[i, j, 0]) < 1e-9:
                    acc[0] = 0
                return _nrm(acc) if np.linalg.norm(acc) > 1e-9 else r

            def vert(c, i, j, q):
                g = c[2]
                n = nrm(i, j, q)
                key = ((c[0], g) if s.lod == 0 else 0, i, j) + tuple(np.round(n, 3))
                if key in cache:
                    return cache[key]
                p = P[i, j].copy()
                if s.lod == 0:
                    r = rc(g)
                    ad = around(i, j)
                    if g in split and abs(p[0]) < 1e-9:
                        p[0] += sx * GAP * 0.5
                    if any(cls[a][b][2] != g and (r or not rc(cls[a][b][2])) for a, b in ad):
                        own = [P[a:a + 2, b:b + 2].reshape(4, 3).mean(0) for a, b in ad if cls[a][b][2] == g]
                        d = np.mean(own, 0) - p
                        d -= n * np.dot(d, n)
                        if abs(P[i, j, 0]) < 1e-6:
                            d[0] = 0
                        L = np.linalg.norm(d)
                        if L > 1e-6:
                            p += d / L * min((r[0] if r else GAP * 0.5) * (1.3 if len(own) == 1 else 1.0), 0.4 * L)
                    if r:
                        p -= (ref if r[1] > 0.02 else N[i, j]) * r[1]
                cache[key] = s.part(c[0]).vert(p, n, tuple(UV[i, j]))
                return cache[key]
            for i in range(na - 1):
                for j in range(nb - 1):
                    c = cls[i][j]
                    if c:
                        s.part(c[0]).face([vert(c, a, b, (i, j)) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], c[1], QN[i, j])
            edges = [((i, j), (i + 1, j), (i, j - 1), (i, j)) for i in range(na - 1) for j in range(1, nb - 1)]
            edges += [((i, j), (i, j + 1), (i - 1, j), (i, j)) for i in range(1, na - 1) for j in range(nb - 1)]
            for A, B, q1, q2 in edges:
                c1, c2 = cls[q1[0]][q1[1]], cls[q2[0]][q2[1]]
                if c1 is None or c2 is None or c1[2] == c2[2]:
                    continue
                r1, r2 = rc(c1[2]), rc(c2[2])
                if sx == 1 and sh["uv"]:
                    s.borders.append((tuple(UV[A]), tuple(UV[B]), bool(r1 or r2)))
                if s.lod > 0:
                    continue
                for c, q, r, ro in ((c1, q1, r1, r2), (c2, q2, r2, r1)):
                    if ro and not r:
                        continue
                    pt = s.part(c[0])
                    pa, pb = pt.v[vert(c, A[0], A[1], q)], pt.v[vert(c, B[0], B[1], q)]
                    qc = P[q[0]:q[0] + 2, q[1]:q[1] + 2].reshape(4, 3).mean(0)
                    if r and ro and r[1] <= ro[1]:
                        continue
                    if r:
                        lift = ref * ro[1] if ro else 0
                        pt.flat([pa, pb, P[B] - lift, P[A] - lift], r[2], qc - (P[A] + P[B]) * 0.5)
                    else:
                        dep = 0.03 if "Door" in c[0] or c[0] == "Tailgate" else FLANGE
                        pt.flat([pa, pb, pb - N[B] * dep, pa - N[A] * dep], c[1], (pa + pb) * 0.5 - qc, DARK if c[1] == "paint" else WHITE)

    def block(s, front, node, mat, x0, x1, y0, y1, off=0.004, thick=0.02, n=2, m=1, both=True, sx=1, lod=0, uv=WHITE, slope=0.0,
              cut=0.0, side_mat=None):
        """A raised block that follows the nose or tail surface (lens, grille bar, step pad, handle): its face
        stands `off` proud of the surface (negative: inside a recess), its sides run `thick` back. slope: y rise
        per metre of x; cut: corners taken off."""
        if s.lod > lod:
            return
        if s.lod > 0:
            n, m, off, cut = max(1, n // 2) if s.lod == 1 else 1, 1, max(off, 0.006 * s.lod), 0
        sg = s.ends[front]["sg"]
        for sd in ((1, -1) if both else (sx,)):
            pt = s.part(node(sd) if callable(node) else node)

            def pos(x, y, o):
                y = y + slope * (abs(x) - min(abs(x0), abs(x1)))
                return np.array([x * sd, y, s.end_z(front, x, y) + sg * o])
            if cut > 0:
                out = [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)]
                c = pt.vert(pos((x0 + x1) / 2, (y0 + y1) / 2, off), (0, 0, sg), uv)
                ids = [pt.vert(pos(x, y, off), (0, 0, sg), uv) for x, y in out]
                for k in range(8):
                    pt.face([c, ids[k], ids[(k + 1) % 8]], mat, (0, 0, sg))
                loop = [pos(x, y, off) for x, y in out]
            else:
                xs, ys = np.linspace(x0, x1, n + 1), np.linspace(y0, y1, m + 1)
                G = [[pos(x, y, off) for y in ys] for x in xs]
                for i in range(n):
                    for j in range(m):
                        pt.flat([G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1]], mat, (0, 0, sg), uv)
                loop = [G[i][0] for i in range(n + 1)] + [G[n][j] for j in range(1, m + 1)] + [G[i][m] for i in range(n - 1, -1, -1)] + \
                       [G[0][j] for j in range(m - 1, 0, -1)]
            if s.lod == 0 and thick > 0:
                cen = np.mean(loop, 0)
                b = np.array([0, 0, -sg * thick])
                for p, q in zip(loop, loop[1:] + loop[:1]):
                    pt.flat([p, q, q + b, p + b], side_mat or mat, (p + q) * 0.5 - cen, uv)

    def lens(s, front, node, mat, x, y, r, off, dome=0.012, bowl="chrome", segs=14, both=True, sx=1, ring=0.012):
        """A round lamp: a domed lens in a bright ring."""
        if s.lod > 0:
            if s.lod == 1:
                s.block(front, node, mat, x - r, x + r, y - r, y + r, n=1, both=both, sx=sx, lod=1)
            return
        sg = s.ends[front]["sg"]
        for sd in ((1, -1) if both else (sx,)):
            pt = s.part(node)
            c = np.array([x * sd, y, s.end_z(front, x, y) + sg * off])
            dirs = [np.array([math.cos(2 * math.pi * k / segs), math.sin(2 * math.pi * k / segs), 0]) for k in range(segs)]
            F = np.array([0, 0, sg])
            tip = pt.vert(c + F * dome, F)
            mid = [pt.vert(c + d * r * 0.6 + F * dome * 0.72, _nrm(F + d * 0.35)) for d in dirs]
            rim = [pt.vert(c + d * r, _nrm(F + d * 0.8)) for d in dirs]
            for k in range(segs):
                k2 = (k + 1) % segs
                pt.face([tip, mid[k], mid[k2]], mat, F)
                pt.face([mid[k], rim[k], rim[k2], mid[k2]], mat, F)
                a, b = c + dirs[k] * r, c + dirs[k2] * r
                a2, b2 = c + dirs[k] * (r + ring) + F * 0.006, c + dirs[k2] * (r + ring) + F * 0.006
                pt.flat([a, b, b2, a2], bowl, F)
                pt.flat([a2, b2, b2 - F * 0.045, a2 - F * 0.045], bowl, dirs[k] + dirs[k2])

    def arch_trim(s, width=0.05, proud=0.02, mat="trim_black", segs=14):
        """Plastic wheel-arch flares: a band round each arch, clipped where a door begins."""
        if s.lod == 2:
            return
        segs = segs if s.lod == 0 else 7
        pt = s.part("Body")
        dz = max(d["z1"] for d in s.doors) + 0.006
        for sx in (1, -1):
            for a in s.axles:
                pr = []
                for k in range(segs + 1):
                    t = math.pi * k / segs
                    d = np.array([0, math.sin(t), math.cos(t)])
                    ri, ro = s.ra - 0.012, s.ra + width
                    pi, po = np.array([0, s.g.wr, a]) + d * ri, np.array([0, s.g.wr, a]) + d * ro
                    if a > 0:
                        po[2] = max(po[2], dz)
                        pi[2] = max(pi[2], dz)
                    hit = s.proj("side", po[2], po[1], sx)
                    xo = abs(hit[0][0]) if hit is not None else float(s.hwz(po[2]))
                    xo = max(xo, float(s.hwz(po[2])) - 0.03)
                    xf = min(xo + proud, s.g.hw + 0.004)
                    c = po - d * min(0.014, width * 0.4)
                    pr.append([np.array(v) for v in ((sx * (xo - 0.012), po[1], po[2]), (sx * xf, c[1], c[2]), (sx * xf, pi[1], pi[2]), (sx * (xf - 0.07), pi[1], pi[2]))] + [d])
                X = np.array([sx, 0, 0.0])
                for A, B in zip(pr[:-1], pr[1:]):
                    d = _nrm(A[4] + B[4])
                    for k, nf in ((0, lambda e: _nrm(X + e * 1.2)), (1, lambda e: X), (2, lambda e: -e)):
                        ids = [pt.vert(p, nf(e)) for p, e in ((A[k], A[4]), (B[k], B[4]), (B[k + 1], B[4]), (A[k + 1], A[4]))]
                        pt.face(ids, mat, nf(d))

    def mirrors2(s, size=(0.17, 0.2, 0.09), mat="trim_black", y_up=0.12, out=0.15, cap=None):
        """Commercial-style mirrors: a chamfered housing on two stubby arms, glass facing back."""
        if s.lod == 2:
            return
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            z = d["z1"] - s.sp["sail"] * 0.6
            hit = s.proj("side", z, s.ys_at(z) + 0.05, sx)
            if hit is None:
                continue
            p, pt = hit[0], s.part(d["node"])
            c = p + np.array([sx * out, y_up - 0.05, 0.01])
            I3 = np.eye(3)
            if s.lod == 1:
                pt.box(c, size, mat, skip=((0, -sx),))
                continue
            pt.pad(c, I3, size, 0.022, mat)
            if cap:
                pt.pad(c + np.array([0, size[1] * 0.18, 0.008]), I3, (size[0] + 0.006, size[1] * 0.66, size[2]), 0.022, cap)
            zb = c[2] - size[2] / 2 - 0.0015
            w, h = size[0] / 2 - 0.026, size[1] / 2 - 0.026
            yl = c[1] - size[1] * 0.2
            pt.flat([(c[0] - w, yl, zb), (c[0] + w, yl, zb), (c[0] + w, c[1] + h, zb), (c[0] - w, c[1] + h, zb)], "chrome", (0, 0, -1))
            pt.flat([(c[0] - w, c[1] - h, zb), (c[0] + w, c[1] - h, zb), (c[0] + w, yl - 0.008, zb), (c[0] - w, yl - 0.008, zb)], "chrome", (0, 0, -1))
            for dy in (-0.045, 0.02):
                pt.beam(p + np.array([-sx * 0.03, dy, 0]), c + np.array([-sx * size[0] * 0.45, dy * 0.8, 0]), 0.045, 0.024, "trim_black")

    def handles2(s, mat="trim_black", dy=-0.10):
        """Pull handles over a dished black cup."""
        if s.lod != 0:
            return
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            z = d["z0"] + 0.15
            y = s.ys_at(z) + dy
            hit = s.proj("side", z, y, sx)
            s.rect(d["node"], "trim_black", "side", z, y - 0.004, 0.13, 0.062, n=2, m=1, off=0.0015, both=False, sx=sx)
            s.part(d["node"]).pad(hit[0] + np.array([sx * 0.02, 0.006, 0]), np.eye(3), (0.018, 0.028, 0.18), 0.006, mat)
            for q in (-0.075, 0.075):
                s.part(d["node"]).box(hit[0] + np.array([sx * 0.008, 0.006, q]), (0.02, 0.022, 0.022), mat)

    def cabin(s, zr, seats=2, wheel_side=-1, cards=True, zhead=None, floor=None):
        """A better cabin than interior(): shaped seats with bolsters, a sculpted dashboard with binnacle, vents
        and centre stack, a round-rimmed three-spoke wheel, console, pedals, door cards with armrests."""
        if s.lod != 0:
            return
        g, z, sp = s.g, s.zones, s.sp
        pt = s.part("Interior")
        M, B, I3 = "interior", "trim_black", np.eye(3)
        hip = g.seat(-1.0)
        fl = floor if floor is not None else float(s.lo(0.0)) + 0.05
        zf = z["cowl"] - 0.03
        wf, wr_ = float(s.hwz(zf)) - 0.075, float(s.hwz(zr)) - 0.075
        yf, yr = s.ys_at(zf) - 0.03, s.ys_at(zr) - 0.03
        up = (0, 1, 0)
        # nothing of the cabin may stand in the rear wheel wells: the floor and back wall narrow between them
        rw = s.ra + 0.03
        za, wi = -g.wzr + rw, g.hw - sp["well"] - 0.02
        tight = seats >= 4 and zr < za < zf and wi < wr_
        over = lambda q: g.wr + math.sqrt(max(rw ** 2 - (q + g.wzr) ** 2, 0.0)) if tight and abs(q + g.wzr) < rw else fl
        if tight:
            wa = float(s.hwz(za)) - 0.075
            pt.flat([(-wf, fl, zf), (wf, fl, zf), (wa, fl, za), (-wa, fl, za)], B, up)
            pt.flat([(-wi, fl, za), (wi, fl, za), (wi, fl, zr), (-wi, fl, zr)], B, up)
        else:
            pt.flat([(-wf, fl, zf), (wf, fl, zf), (wr_, fl, zr), (-wr_, fl, zr)], B, up)
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wf, yf, zf), (-wf, yf, zf)], B, (0, 0, -1))
        if tight:
            yo = min(over(zr), yr - 0.01)
            pt.flat([(-wi, fl, zr), (wi, fl, zr), (wi, yo, zr), (-wi, yo, zr)], M, (0, 0, 1))
            pt.flat([(-wr_, yo, zr), (wr_, yo, zr), (wr_, yr, zr), (-wr_, yr, zr)], M, (0, 0, 1))
        else:
            pt.flat([(-wr_, fl, zr), (wr_, fl, zr), (wr_, yr, zr), (-wr_, yr, zr)], M, (0, 0, 1))
        dr = [d for d in s.doors if d["lr"] > 0][0]
        spans, cur = [], zf
        for d in sorted([d for d in s.doors if d["lr"] > 0], key=lambda d: -d["z1"]):
            spans.append((cur, d["z1"]))
            cur = d["z0"]
        for a, b in spans + [(cur, zr)]:
            if a - b > 0.02:
                for sx in (1, -1):
                    xa, xb = sx * (float(s.hwz(a)) - 0.072), sx * (float(s.hwz(b)) - 0.072)
                    pt.flat([(xa, over(a), a), (xb, over(b), b), (xb, s.ys_at(b) - 0.03, b), (xa, s.ys_at(a) - 0.03, a)], M, (-sx, 0, 0))
        # dashboard: one section swept across the car
        yd = yf + 0.012
        sec = [(0.0, 0.0), (-0.12, 0.022), (-0.25, 0.01), (-0.30, -0.03), (-0.285, -0.085), (-0.25, -0.10), (-0.25, -0.20), (-0.17, -0.30), (0.0, -0.32)]
        for k, ((za, ya), (zb, yb)) in enumerate(zip(sec[:-1], sec[1:])):
            nn = np.array([0, -(zb - za) * -1, (yb - ya)]) * 1.0
            nn = np.array([0.0, za - zb, yb - ya])
            pt.flat([(-wf, yd + ya, zf + za), (wf, yd + ya, zf + za), (wf, yd + yb, zf + zb), (-wf, yd + yb, zf + zb)], B if k < 4 else M, nn)
        xw = wheel_side * abs(hip[0])
        face = zf - 0.293
        pt.pad((xw, yd + 0.035, zf - 0.21), I3, (0.36, 0.09, 0.19), 0.03, B)                          # binnacle
        for dx in (-0.075, 0.075):
            pt.cyl((xw + dx, yd + 0.035, zf - 0.30), (xw + dx, yd + 0.035, zf - 0.309), 0.036, 10, "chrome", cap_b=M)
        pt.pad((0, yd - 0.12, zf - 0.265), I3, (0.25, 0.27, 0.09), 0.018, B)                           # centre stack
        pt.box((0, yd - 0.055, zf - 0.312), (0.18, 0.085, 0.006), "rubber")                       # blank screen
        for dx in (-0.06, 0.0, 0.06):
            pt.cyl((dx, yd - 0.17, zf - 0.305), (dx, yd - 0.17, zf - 0.33), 0.019, 8, "chrome", cap_b=B)
        for vx in (-wf + 0.10, wf - 0.10):                                                         # end vents
            for k in range(3):
                pt.box((vx, yd - 0.045 - 0.018 * k, face - 0.004), (0.12, 0.007, 0.012), "chrome" if k == 1 else M)
        pt.box((-xw, yd - 0.15, zf - 0.256), (0.42, 0.012, 0.012), "chrome")                         # glovebox lip
        # steering wheel
        ax = _nrm(np.array([0, 0.46, -0.9]))
        wc = np.array([xw, yd - 0.035, zf - 0.47])
        rr = np.cross(ax, (1, 0, 0))
        R, r = 0.185, 0.015
        ring = []
        nseg = 18
        for k in range(nseg):
            t = 2 * math.pi * k / nseg
            d = np.array([1.0, 0, 0]) * math.cos(t) + rr * math.sin(t)
            ring.append([pt.vert(wc + d * (R + r * c1) + ax * r * c2, _nrm(d * c1 + ax * c2)) for c1, c2 in ((1, 0), (0.0, 1), (-1, 0), (0, -1))])
        for k in range(nseg):
            for q in range(4):
                pt.face([ring[k][q], ring[k][(q + 1) % 4], ring[(k + 1) % nseg][(q + 1) % 4], ring[(k + 1) % nseg][q]], B)
        pt.pad(wc - ax * 0.012, (np.array([1.0, 0, 0]), rr, ax), (0.13, 0.11, 0.05), 0.02, M)
        dn = rr if rr[1] < 0 else -rr
        for d in (np.array([1.0, 0, 0]), np.array([-1.0, 0, 0]), dn):
            pt.beam(wc + d * 0.05 - ax * 0.01, wc + d * R - ax * 0.004, 0.034, 0.014, "chrome", ax)
        pt.beam(wc - ax * 0.03, wc - ax * 0.26, 0.07, 0.06, B)
        for sg in (1, -1):
            pt.beam(wc - ax * 0.05 + np.array([sg * 0.04, 0, 0]), wc - ax * 0.045 + np.array([sg * 0.15, 0.02, 0]), 0.014, 0.012, B)
        # console, gear lever, handbrake, pedals
        cz = zf - 0.42
        pt.pad((0, fl + 0.10, (cz + hip[2] + 0.1) / 2), I3, (0.2, 0.2, cz - hip[2] + 0.28), 0.03, B)
        pt.cyl((0, fl + 0.18, cz - 0.08), (0, fl + 0.36, cz - 0.12), 0.009, 6, "chrome")
        pt.blob((0, fl + 0.38, cz - 0.125), (0.024, 0.03, 0.024), M, 8, 4)
        pt.beam((0.0, fl + 0.22, hip[2] + 0.06), (0.0, fl + 0.27, hip[2] + 0.24), 0.025, 0.025, M)
        for dx in (-0.12, 0.0, 0.12):
            pt.box((xw + dx, fl + 0.13, zf - 0.12), (0.06, 0.07, 0.015), "chrome")
        for lr in (-1.0, 1.0):
            s.seat2(pt, g.seat(lr), fl)
        if seats >= 4:
            s.rear_cabin(pt, zr, fl, yr, wr_)
        # headlining and pillars
        z0h = zhead if zhead is not None else zr
        cand = sorted({z["cowl"] - sp["scuttle"], z["hdr_f"] + 0.03, 0.5 * (z["hdr_f"] + z0h), z0h, z["sg_rear"]} | {d[e] for d in s.doors for e in ("z0", "z1")} | {z["hdr_r"], z["hdr_r"] - 0.05, min(d["z0"] for d in s.doors) - 0.04})
        cand = [c for c in cand if z0h - 1e-6 <= c < z["cowl"]]
        tags = [q for q in ("sh", "g2", "k", "t1", "t1a", "t2", "c1") if q in s.ALL]
        Q = s.rings(np.array(cand))[:, [s.ALL.index(t) for t in tags], :]
        for sx in (1, -1):
            for i in range(len(cand) - 1):
                zm = 0.5 * (cand[i] + cand[i + 1])
                for j in range(len(tags) - 1):
                    c = s.classify(zm, row_kind(tags[j], tags[j + 1]), tags[j], sx)
                    if c is None or "glass" in c[2] or c[0] not in ("Body", "Boot") or c[2] == "lampr":
                        continue
                    cen = np.array([0, hip[1] + 0.2, zm])
                    q = [p * np.array([sx, 1, 1.0]) for p in (Q[i, j], Q[i + 1, j], Q[i + 1, j + 1], Q[i, j + 1])]
                    q = [p + _nrm(cen - p) * 0.022 for p in q]
                    pt.flat(q, M, cen - (q[0] + q[2]) * 0.5)
        if cards:
            for d in s.doors:
                sx = 1 if d["lr"] > 0 else -1
                zz = np.linspace(d["z0"] + 0.014, d["z1"] - 0.014, 9 if d["rear"] else 3)      # a rear door's card follows the wheel arch
                mid = len(zz) // 2
                Pd = s.rings(zz)[:, [s.ALL.index("s1"), s.ALL.index("sh")], :] * np.array([sx, 1, 1.0])
                Pd[:, 0, 0] = Pd[:, 1, 0]
                dp = s.part(d["node"])
                off = np.array([sx * 0.06, 0, 0])
                for i in range(len(zz) - 1):
                    dp.flat([p - off for p in (Pd[i, 0], Pd[i + 1, 0], Pd[i + 1, 1], Pd[i, 1])], M, (-sx, 0, 0))
                    dp.flat([Pd[i, 1] - off, Pd[i + 1, 1] - off, Pd[i + 1, 1] - off * 0.2, Pd[i, 1] - off * 0.2], B, up)
                for e in (0, len(zz) - 1):
                    dp.flat([Pd[e, 0] - off, Pd[e, 1] - off, Pd[e, 1], Pd[e, 0]], M, (0, 0, -1 if e == 0 else 1))
                xi, zc = Pd[mid, 1, 0] - sx * 0.06, float(zz[mid])
                yt = Pd[mid, 1, 1]
                lk = min(1.0, (d["z1"] - d["z0"]) / 1.2)
                dp.pad((xi - sx * 0.03, yt - 0.20, zc - 0.05 * lk + (0.08 if d["rear"] else 0)), I3, (0.07, 0.05, 0.5 * lk), 0.015, B)       # armrest
                dp.box((xi - sx * 0.012, yt - 0.10, zc + 0.27 * lk), (0.02, 0.022, 0.12), "chrome")         # inside handle
                if d["rear"]:
                    continue
                dp.pad((xi - sx * 0.012, float(Pd[mid, 0, 1]) + 0.09, zc), I3, (0.05, 0.12, 0.6), 0.015, B)  # door pocket

    def backing(s, z, lo="s0", hi="k", half=0.03, dep=0.02):
        """A dark strip behind a shut line across the side at z, so no light shows through the gap."""
        if s.lod != 0:
            return
        a, b = s.ALL.index(lo), s.ALL.index(hi)
        R = s.rings(np.array([z - half, z + half]))[:, a:b + 1, :]
        for sx in (1, -1):
            for j in range(R.shape[1] - 1):
                q = [p * np.array([sx, 1, 1.0]) - np.array([sx * dep, 0, 0]) for p in (R[0, j], R[1, j], R[1, j + 1], R[0, j + 1])]
                s.part("Body").flat(q, "trim_black", (sx, 0, 0))

    def sill_backing(s, dep=0.072, below=0.08, above=0.03):
        """The same along the bottom of each door, between the door and the sill."""
        if s.lod != 0:
            return
        for d in s.doors:
            sx = 1 if d["lr"] > 0 else -1
            R = s.rings(np.linspace(d["z0"], d["z1"], 6))[:, s.ALL.index("s1"), :] * np.array([sx, 1, 1.0]) - np.array([sx * dep, 0, 0])
            h = np.array([0, above, 0])
            # over the rear wheel the door ends at the arch lip: nothing may hang below it into the opening
            dn = [np.array([0, 0.0 if s.in_arch(float(p[2])) else below, 0]) for p in R]
            for a, b, ga, gb in zip(R[:-1], R[1:], dn[:-1], dn[1:]):
                s.part("Body").flat([a - ga, b - gb, b + h, a + h], "trim_black", (sx, 0, 0))

    def downpipe(s):
        """The run of exhaust pipe from the tailpipe up under the floor."""
        if s.lod == 0:
            x, y, z = s.tip
            b = (x * 0.75, float(s.lo(z + 0.75)) + 0.02, z + 0.75)
            s.part("Exhaust").cyl((x, y, z + 0.30), b, 0.026, 8, "trim_black")

    def seat2(s, pt, h, fl, w=0.5):
        M, B = "interior", "trim_black"
        X = np.array([1.0, 0, 0])
        pt.box((h[0], (fl + h[1] - 0.2) * 0.5, h[2] + 0.1), (0.40, max(h[1] - 0.2 - fl, 0.02), 0.42), B, skip=((1, -1), (1, 1)))
        a = math.radians(8)
        cu, cf = np.array([0, math.cos(a), -math.sin(a)]), np.array([0, math.sin(a), math.cos(a)])
        base = np.array([h[0], h[1] - 0.13, h[2] + 0.12])
        pt.pad(base, (X, cu, cf), (w - 0.1, 0.13, 0.50), 0.035, M)
        for sg in (1, -1):
            pt.pad(base + X * sg * (w / 2 - 0.045) + cu * 0.022, (X, cu, cf), (0.095, 0.15, 0.46), 0.035, B)
        b = _nrm(np.array([0, 1, -0.27]))
        n = np.cross(X, b)
        bc = np.array([h[0], h[1] + 0.21, h[2] - 0.19])
        pt.pad(bc, (X, b, n), (w - 0.12, 0.60, 0.11), 0.035, M)
        for sg in (1, -1):
            pt.pad(bc + X * sg * (w / 2 - 0.05) + n * 0.022 - b * 0.03, (X, b, n), (0.09, 0.50, 0.13), 0.035, B)
            pt.cyl(bc + X * sg * 0.055 + b * 0.29, bc + X * sg * 0.055 + b * 0.36, 0.007, 5, "chrome")
        pt.pad(bc + b * 0.405 + n * 0.012, (X, b, n), (0.26, 0.16, 0.09), 0.03, M)

    # ---- finish
    def tris(s):
        return {k: p.tris() for k, p in s.parts.items()}

    def make(s, prefix="", glass=None):
        """Blender objects for every node (and the marker empties at LOD0). -> {name: object}"""
        obs = {}
        order = ["Body", "Door_FL", "Door_FR", "Door_RL", "Door_RR", "Bonnet", "Boot", "Glass", "Interior", "Lights_Head",
                 "Lights_Tail", "Lights_Indicator", "Lights_Reverse", "Plate_F", "Plate_R", "Exhaust"]
        for name in order + [k for k in s.parts if k not in order]:
            if name not in s.parts or not s.parts[name].f:
                continue
            if glass:
                s.parts[name].m = [glass if m == "glass" else m for m in s.parts[name].m]
            obs[name] = make_object(prefix + name, s.parts[name], s.origins.get(name, (0, 0, 0)))
        if s.lod == 0:
            g = s.g
            sr, sl = g.sills()
            obs["Seat_Driver"] = make_empty(prefix + "Seat_Driver", g.seat(-1.0))
            obs["Seat_Passenger"] = make_empty(prefix + "Seat_Passenger", g.seat(1.0))
            obs["Sill_L"] = make_empty(prefix + "Sill_L", sl)
            obs["Sill_R"] = make_empty(prefix + "Sill_R", sr)
            if "Exhaust" in obs and hasattr(s, "tip"):
                obs["ExhaustTip"] = make_empty(prefix + "ExhaustTip", s.tip, obs["Exhaust"])
        return obs


class CarE(Car):
    """Set E additions: slabs laid on the shell or the nose / tail sheets, reflector lamps, linings, a rear bench."""

    # ---- surfaces: pos(a, b, o) -> point, o metres proud
    def face_pos(s, front):
        sg = s.ends[front]["sg"]
        return lambda x, y, o: np.array([x, y, s.end_z(front, x, y) + sg * o])

    def shell_pos(s, ra, rb):
        """pos(z, u, o): u 0..1 between two rows of the shell (+x half)."""
        ia, ib = s.ALL.index(ra), s.ALL.index(rb)

        def at(z, u):
            R = s.rings(np.array([z]))[0]
            return R[ia] + (R[ib] - R[ia]) * u

        def pos(z, u, o):
            p = at(z, u)
            t = at(min(z + 0.01, s.zN), u) - at(max(z - 0.01, s.zT), u)
            w = at(z, 1.0) - at(z, 0.0)
            n = _nrm(np.cross(t, w))
            c = p - np.array([0, 0.7, float(np.clip(z, s.zT + 0.8, s.zN - 0.8))])
            return p + (n if np.dot(n, c) > 0 else -n) * o
        return pos

    def slab(s, node, mat, pos, a0, a1, b0, b1, off=0.004, thick=0.02, na=1, nb=1, ribs=0, h=0.004, axis=0, both=True, sx=1,
             lod=0, side_mat=None, top=None):
        """A raised block over pos. ribs: that many flutes across a (axis 0) or b (axis 1). top(t): shifts b1 along a."""
        if s.lod > lod:
            return
        if s.lod:
            ribs, thick, na, nb, off = 0, 0, 1, 1, max(off, 0.006 * s.lod)
        if ribs:
            na, nb = (2 * ribs, nb) if axis == 0 else (na, 2 * ribs)
        am, bm = 0.5 * (a0 + a1), 0.5 * (b0 + b1)
        N0 = _nrm(pos(am, bm, off + 0.02) - pos(am, bm, off))
        for sd in ((1, -1) if both else (sx,)):
            m = np.array([sd, 1, 1.0])
            pt = s.part(node(sd) if callable(node) else node)
            G = []
            for i in range(na + 1):
                a = a0 + (a1 - a0) * i / na
                hi_ = b1 + (top(i / na) if top else 0.0)
                G.append([pos(a, b0 + (hi_ - b0) * j / nb, off + (h if ribs and (i if axis == 0 else j) % 2 else 0.0)) * m for j in range(nb + 1)])
            for i in range(na):
                for j in range(nb):
                    pt.flat([G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1]], mat, N0 * m)
            if thick > 0:
                loop = [G[i][0] for i in range(na + 1)] + [G[na][j] for j in range(1, nb + 1)] + [G[i][nb] for i in range(na - 1, -1, -1)] + \
                       [G[0][j] for j in range(nb - 1, 0, -1)]
                cen = np.mean(loop, 0)
                b_ = -N0 * m * thick
                for p, q in zip(loop, loop[1:] + loop[:1]):
                    pt.flat([p, q, q + b_, p + b_], side_mat or mat, (p + q) * 0.5 - cen)

    def rect_lamp(s, node, mat, pos, a0, a1, b0, b1, off=-0.006, deep=0.02, edge=0.010, ribs=4, axis=0, both=True, sx=1, lod=0):
        """A lamp with a bright sloping reflector frame round a fluted lens set `deep` behind it."""
        if s.lod > lod:
            return
        if s.lod:
            s.slab(node, mat, pos, a0, a1, b0, b1, both=both, sx=sx, lod=lod)
            return
        N0 = _nrm(pos((a0 + a1) / 2, (b0 + b1) / 2, 0.02) - pos((a0 + a1) / 2, (b0 + b1) / 2, 0))
        ea = edge * (1 if a1 > a0 else -1)
        for sd in ((1, -1) if both else (sx,)):
            m = np.array([sd, 1, 1.0])
            pt = s.part(node)
            o = [pos(a, b, off) * m for a, b in ((a0, b0), (a1, b0), (a1, b1), (a0, b1))]
            i_ = [pos(a, b, off - deep) * m for a, b in ((a0 + ea, b0 + edge), (a1 - ea, b0 + edge), (a1 - ea, b1 - edge), (a0 + ea, b1 - edge))]
            cen = np.mean(o, 0) + N0 * m * 0.03
            for k in range(4):
                k2 = (k + 1) % 4
                pt.flat([o[k], o[k2], i_[k2], i_[k]], "chrome", cen - (o[k] + i_[k2]) * 0.5)
        s.slab(node, mat, pos, a0 + ea, a1 - ea, b0 + edge, b1 - edge, off=off - deep + 0.001, thick=0, ribs=ribs, axis=axis, h=0.005, both=both, sx=sx)

    def round_lamp(s, front, node, mat, x, y, r, off=-0.004, deep=0.03, segs=18, ring="chrome", rw=0.009, both=True, lod=0, bulb=True, flutes=0):
        """A round lamp: a bright ring, a dished reflector and a domed bulb shield in the middle; or (flutes) a
        bright sloping reflector edge round a domed lens moulded in that many pairs of upright flutes."""
        if s.lod:
            q = 0.86
            s.block(front, node, mat, x - r * q, x + r * q, y - r * q, y + r * q, n=1, both=both, lod=lod)
            return
        sg = s.ends[front]["sg"]
        F = np.array([0, 0, sg])
        for sd in ((1, -1) if both else (1,)):
            pt = s.part(node)
            c = np.array([x * sd, y, s.end_z(front, x, y) + sg * off])
            D = [np.array([math.cos(2 * math.pi * k / segs), math.sin(2 * math.pi * k / segs), 0]) for k in range(segs)]
            prof = [(r + rw, -0.03, 1.0, 0.0), (r + rw, 0.004, 1.0, 0.6), (r, 0.004, -0.3, 1.0)]
            bowl = [(r, 0.003, -0.9, 0.6), (r * 0.80, -deep * 0.55, -0.7, 0.9), (r * 0.42, -deep, -0.15, 1.0)]
            shield = [(r * 0.42, -deep, 0.9, 0.2), (r * 0.34, -deep * 0.45, 0.6, 0.8), (0.0, -deep * 0.3, 0.0, 1.0)]
            if not bulb:
                bowl, shield = [], [(r, 0.0, 0.5, 1.0), (r * 0.6, 0.008, 0.25, 1.0), (0.0, 0.011, 0.0, 1.0)]
            if flutes:
                R = r * 0.90
                bowl, shield = [(r, 0.003, -0.9, 0.5), (R, -deep * 0.5, -0.9, 0.5)], []
                xs = [-R * math.cos(math.pi * k / (2 * flutes)) for k in range(2 * flutes + 1)]
                hy = [math.sqrt(max(R * R - a * a, 0.0)) for a in xs]
                oo = [-deep * 0.5 + 0.016 * (1 - (a / R) ** 2) + (0.0035 if k % 2 else 0.0) for k, a in enumerate(xs)]
                for k in range(2 * flutes):
                    q = [c + np.array([a, b, 0]) + F * o for a, b, o in ((xs[k], -hy[k], oo[k]), (xs[k + 1], -hy[k + 1], oo[k + 1]), (xs[k + 1], hy[k + 1], oo[k + 1]), (xs[k], hy[k], oo[k]))]
                    if k == 0:
                        q = q[:3]
                    elif k == 2 * flutes - 1:
                        q = [q[0], q[1], q[3]]
                    pt.flat(q, mat, F)
            for pr, mt in ((prof, ring), (bowl, "chrome" if flutes else mat), (shield, "chrome" if bulb else mat)):
                if not pr:
                    continue
                ids = [[pt.vert(c + d * a + F * b, _nrm(d * nd + F * nf)) for a, b, nd, nf in pr] for d in D]
                for k in range(segs):
                    k2 = (k + 1) % segs
                    for i in range(len(pr) - 1):
                        q = [ids[k][i], ids[k2][i], ids[k2][i + 1], ids[k][i + 1]]
                        pt.face(q if pr[i + 1][0] > 0 else q[:3], mt, sum(pt.n[v] for v in q))

    def loft(s, node, mat, secs, cap=True):
        """Sections [[p, ...], ...] (closed convex loops with the same number of points) joined up, flat shaded."""
        pt = s.part(node)
        for A, B in zip(secs[:-1], secs[1:]):
            n = len(A)
            cen = (np.mean(A, 0) + np.mean(B, 0)) * 0.5
            for k in range(n):
                k2 = (k + 1) % n
                pt.flat([A[k], B[k], B[k2], A[k2]], mat, (A[k] + A[k2] + B[k] + B[k2]) * 0.25 - cen)
        if cap:
            for A, o in ((secs[0], secs[1]), (secs[-1], secs[-2])):
                for k in range(1, len(A) - 1):
                    pt.flat([A[0], A[k], A[k + 1]], mat, np.mean(A, 0) - np.mean(o, 0))

    def lining(s, node, dep=0.018, mat="interior"):
        """The inside skin of an opening panel (call before anything is fitted to it)."""
        if s.lod or node not in s.parts:
            return
        pt = s.parts[node]
        for f, m in list(zip(pt.f, pt.m)):
            if m != "paint" or tuple(pt.uv[f[0]]) == DARK:
                continue
            q = [pt.v[i] - pt.n[i] * dep for i in f]
            n = -_nrm(sum(pt.n[i] for i in f))
            if len(q) == 4 and min(np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])), np.linalg.norm(np.cross(q[2] - q[0], q[3] - q[0]))) > 1e-9:
                pt.flat(q, mat, n)

    def mirrors3(s, size=(0.175, 0.112, 0.09), mat="paint", y_up=0.075, out=0.106):
        """Car mirrors: a chamfered, slightly swept housing on one short foot at the corner of the window."""
        if s.lod == 2:
            return
        for d in s.doors:
            if d["rear"]:
                continue
            sx = 1 if d["lr"] > 0 else -1
            z = d["z1"] - s.sp["sail"] * 0.55
            hit = s.proj("side", z, s.ys_at(z) + 0.035, sx)
            p, pt = hit[0], s.part(d["node"])
            c = p + np.array([sx * out, y_up - 0.035, 0.0])
            if s.lod == 1:
                pt.box(c, size, mat, skip=((0, -sx),))
                continue
            a = math.radians(9) * sx
            X = np.array([math.cos(a), 0, -math.sin(a)])
            Z = np.cross(X, (0, 1, 0))
            pt.pad(c, (X, (0, 1, 0), Z), size, 0.024, mat)
            w, h = size[0] / 2 - 0.018, size[1] / 2 - 0.018
            b = c - Z * (size[2] / 2 + 0.002)
            Y = np.array([0, 1.0, 0])
            pt.flat([b - X * (w + 0.006) - Y * (h + 0.006), b + X * (w + 0.006) - Y * (h + 0.006), b + X * (w + 0.006) + Y * (h + 0.006), b - X * (w + 0.006) + Y * (h + 0.006)], "trim_black", -Z)
            b = b - Z * 0.001
            pt.flat([b - X * w - Y * h, b + X * w - Y * h, b + X * w + Y * h, b - X * w + Y * h], "chrome", -Z)
            pt.pad(p + np.array([sx * 0.005, 0, 0]), np.eye(3), (0.03, 0.07, 0.085), 0.01, "trim_black")
            pt.beam(p + np.array([0, -0.004, 0]), c + np.array([-sx * size[0] * 0.3, -size[1] * 0.36, 0]), 0.06, 0.03, "trim_black")

    def rear_cabin(s, pt, zr, fl, yr, wr_):
        """Rear bench with two shaped backs and head rests, wheel housings, parcel shelf, luggage bay, mirror."""
        M, B, I3 = "interior", "trim_black", np.eye(3)
        g, z = s.g, s.zones
        h = g.seat(1.0, True)
        h[2] = max(h[2], zr + 0.34)
        X = np.array([1.0, 0, 0])
        w = 2 * min(abs(h[0]) + 0.26, wr_ - 0.02, g.hw - s.sp["well"] - 0.025)      # between the wheel housings
        a = math.radians(9)
        cu, cf = np.array([0, math.cos(a), -math.sin(a)]), np.array([0, math.sin(a), math.cos(a)])
        pt.pad((0, h[1] - 0.13, h[2] + 0.10), (X, cu, cf), (w, 0.15, 0.50), 0.035, M)
        pt.box((0, (fl + h[1] - 0.2) / 2, h[2] + 0.06), (w - 0.1, h[1] - 0.2 - fl, 0.42), B, skip=((1, -1), (1, 1)))
        b = _nrm(np.array([0, 1, -0.3]))
        n = np.cross(X, b)
        for sg in (1, -1):
            c = np.array([sg * w * 0.25, h[1] + 0.17, h[2] - 0.19])
            pt.pad(c, (X, b, n), (w * 0.5 - 0.012, 0.54, 0.12), 0.035, M)
            pt.pad(c + n * 0.05 - b * 0.02, (X, b, n), (w * 0.5 - 0.2, 0.40, 0.05), 0.02, B)
            pt.pad(c + b * 0.34, (X, b, n), (0.23, 0.13, 0.075), 0.028, M)
            r = s.ra + 0.03                                           # wheel housing
            xi, xo = g.hw - s.sp["well"] - 0.02, float(s.hwz(-g.wzr)) - 0.08
            z0, z1 = max(zr, -g.wzr - r), -g.wzr + r
            if xo > xi and z1 > z0:      # a drum round the outside of the wheel-arch liner, open to the wheel
                t0 = math.acos(max(min((z0 + g.wzr) / r, 1.0), -1.0))
                arc = [(max(g.wr + r * math.sin(t0 * k / 8), fl), -g.wzr + r * math.cos(t0 * k / 8)) for k in range(9)]
                ctr = np.array([0, g.wr, -g.wzr])
                for (ya, a_), (yb, b_) in zip(arc[:-1], arc[1:]):
                    pt.flat([(sg * xi, ya, a_), (sg * xo, ya, a_), (sg * xo, yb, b_), (sg * xi, yb, b_)], B, np.array([0, (ya + yb) / 2, (a_ + b_) / 2]) - ctr)
                    pt.flat([(sg * xi, fl, a_), (sg * xi, fl, b_), (sg * xi, yb, b_), (sg * xi, ya, a_)], B, (-sg, 0, 0))
                pt.flat([(sg * xi, fl, z1), (sg * xo, fl, z1), (sg * xo, g.wr, z1), (sg * xi, g.wr, z1)], B, (0, 0, 1))
        # parcel shelf and luggage bay
        zs = z["rb"] + 0.02
        ws = float(s.hwz(zs)) - 0.1
        ysf = s.ys_at(zs) - 0.05
        pt.flat([(-wr_, yr, zr), (wr_, yr, zr), (ws, ysf, zs), (-ws, ysf, zs)], B, (0, 1, 0))
        ze, wb, yf = s.zT + 0.03, min(ws, g.hw - s.sp["well"] - 0.01), 0.46
        pt.flat([(-wb, yf, zr), (wb, yf, zr), (wb, yf, ze), (-wb, yf, ze)], B, (0, 1, 0))
        for sg in (1, -1):
            pt.flat([(sg * wb, yf, zr), (sg * wb, yf, ze), (sg * wb, ysf, ze), (sg * wb, yr, zr)], M, (-sg, 0, 0))
        pt.flat([(-wb, yf, zr), (wb, yf, zr), (wb, yr, zr), (-wb, yr, zr)], M, (0, 0, -1))
        # interior mirror, sun visors, engine tray under the bonnet
        zh = z["hdr_f"] + 0.0
        yh = float(s.hi(zh)) - 0.05
        pt.beam((0, yh, zh + 0.03), (0, yh - 0.06, zh + 0.06), 0.014, 0.014, B)
        pt.pad((0, yh - 0.085, zh + 0.05), I3, (0.22, 0.06, 0.03), 0.012, B)
        pt.flat([(x, y, zh + 0.034) for x, y in ((-0.095, yh - 0.107), (0.095, yh - 0.107), (0.095, yh - 0.063), (-0.095, yh - 0.063))], "chrome", (0, 0, -1))
        for sg in (1, -1):
            pt.pad((sg * abs(h[0]), yh - 0.012, zh - 0.05), I3, (0.34, 0.016, 0.14), 0.006, M)
        zf = z["cowl"] - 0.02
        wt, ze = g.hw - 0.22, s.zN - 0.06
        yt = float(s.hi(ze)) - 0.14
        pt.flat([(-wt, yt, zf), (wt, yt, zf), (wt, yt, ze), (-wt, yt, ze)], B, (0, 1, 0))
        pt.flat([(-wt, yt, zf), (wt, yt, zf), (wt, s.ys_at(zf) - 0.03, zf), (-wt, s.ys_at(zf) - 0.03, zf)], B, (0, 0, 1))


# ============================================================================================ AO texture

def _srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def bake_ao(car, occluders, name, W=1024, H=512, samples=48, dist=0.55, floor=0.4, gain=1.15, gamma=1.0, line=1.0):
    """Ambient occlusion of the whole body (wheels fitted, standing on the ground) baked into the paint atlas,
    with the shut lines drawn in, saved to assets/textures/car/<name>.png. Returns the Blender image."""
    sc = bpy.context.scene
    P, N = car.P, car.N
    nz, nr = P.shape[:2]
    pt = Part()
    idx = [[pt.vert(P[i, j] + N[i, j] * 0.0015, N[i, j], tuple(car.UV[i, j])) for j in range(nr)] for i in range(nz)]
    for i in range(nz - 1):
        for j in range(nr - 1):
            if not car.removed(i, j):
                pt.face([idx[i][j], idx[i + 1][j], idx[i + 1][j + 1], idx[i][j + 1]], "paint")
    for sh in car.sheets:
        if sh["uv"] is None:
            continue
        Q, QN, UV = sh["P"], sh["N"], sh["UV"]
        na, nb = Q.shape[:2]
        ids = [[pt.vert(Q[i, j] + QN[i, j] * 0.0015, QN[i, j], tuple(UV[i, j])) for j in range(nb)] for i in range(na)]
        for i in range(na - 1):
            for j in range(nb - 1):
                c = sh["cls"](i, j, 1)
                if c and c[1] == "paint":
                    pt.face([ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]], "paint", sh["QN"][i, j])
    tmp = make_object("_ao_shell", pt)
    if car.sharp is not None:      # creased bodies: bake with face normals, so a crease does not smear the light
        try:
            tmp.data.polygons.foreach_set("use_smooth", [False] * len(tmp.data.polygons))
            at = tmp.data.attributes.get("custom_normal")
            if at is not None:
                tmp.data.attributes.remove(at)
        except Exception as e:
            log("  flat bake normals:", e)
    gm =bpy.data.meshes.new("_ao_ground")
    gm.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("_ao_ground", gm)
    sc.collection.objects.link(ground)
    img = bpy.data.images.new("_ao_bake", W, H, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    bm = bpy.data.materials.new("_ao_mat")
    bm.use_nodes = True
    tx = bm.node_tree.nodes.new("ShaderNodeTexImage")
    tx.image = img
    bm.node_tree.nodes.active = tx
    tmp.data.materials.clear()
    tmp.data.materials.append(bm)
    sc.render.engine = "CYCLES"
    try:
        sc.cycles.device = "CPU"
        sc.cycles.samples = samples
        sc.cycles.use_denoising = False
        sc.cycles.use_adaptive_sampling = False
    except Exception as e:
        log("  cycles settings:", e)
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    try:
        sc.world.light_settings.distance = dist
    except Exception as e:
        log("  ao distance:", e)
    keep = {o.name for o in occluders} | {tmp.name, ground.name}
    saved = {o.name: o.hide_render for o in sc.objects}
    for o in sc.objects:
        o.hide_render = o.name not in keep
        o.select_set(False)
    tmp.select_set(True)
    bpy.context.view_layer.objects.active = tmp
    ok = True
    try:
        bpy.ops.object.bake(type="AO", margin=4, use_clear=True, target="IMAGE_TEXTURES", save_mode="INTERNAL")
    except Exception as e:
        log("  AO bake failed:", e)
        ok = False
    for o in sc.objects:
        if o.name in saved:
            o.hide_render = saved[o.name]
    a = np.empty(W * H * 4, np.float32)
    img.pixels.foreach_get(a)
    ao = a.reshape(H, W, 4)[..., 0].copy() if ok else np.ones((H, W), np.float32)
    # soften the noise, then keep the paint bright: AO only ever takes off part of the light
    k = np.array([1, 4, 6, 4, 1], np.float32) / 16
    for ax in (0, 1):
        ao = sum(np.roll(ao, d - 2, ax) * k[d] for d in range(5))
    t = floor + (1.0 - floor) * np.clip(ao * gain, 0, 1) ** gamma
    # shut lines
    lines = np.zeros((H, W), np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    for (u0, v0), (u1, v1), gl in car.borders:
        a0, b0 = np.array([u0 * W, v0 * H]), np.array([u1 * W, v1 * H])
        x0, x1 = int(max(0, min(a0[0], b0[0]) - 4)), int(min(W, max(a0[0], b0[0]) + 5))
        y0, y1 = int(max(0, min(a0[1], b0[1]) - 4)), int(min(H, max(a0[1], b0[1]) + 5))
        if x1 <= x0 or y1 <= y0:
            continue
        px, py = xx[y0:y1, x0:x1] + 0.5, yy[y0:y1, x0:x1] + 0.5
        d = b0 - a0
        L2 = max(float(d @ d), 1e-9)
        tt = np.clip(((px - a0[0]) * d[0] + (py - a0[1]) * d[1]) / L2, 0, 1)
        dist_ = np.hypot(px - (a0[0] + tt * d[0]), py - (a0[1] + tt * d[1]))
        v = np.clip(1.6 * line - dist_, 0, 1) * (0.4 if gl else 0.6)
        lines[y0:y1, x0:x1] = np.maximum(lines[y0:y1, x0:x1], v)
    t = t * (1 - lines)
    t[:int(0.05 * H), :] = 1.0
    t[:int(0.05 * H), int(0.05 * W):int(0.09 * W)] = 0.12
    out = np.ones((H, W, 4), np.float32)
    out[..., :3] = _srgb(t)[..., None]
    path = os.path.join(TEX, name + ".png")
    old = bpy.data.images.get(name)
    if old:
        bpy.data.images.remove(old)
    res = bpy.data.images.new(name, W, H, alpha=False)
    res.pixels.foreach_set(out.ravel())
    res.filepath_raw = path
    res.file_format = "PNG"
    res.save()
    for o in (tmp, ground):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.images.remove(img)
    bpy.data.materials.remove(bm)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                    'compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\n'
                    'compress/normal_map=2\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n'
                    'roughness/mode=0\ndetect_3d/compress_to=0\n')
    log("  AO %s.png %dx%d (%s), %d shut-line edges" % (name, W, H, "baked" if ok else "NOT baked", len(car.borders)))
    return res


# ============================================================================================ export

def _write_glb(path, js, binary):
    j = json.dumps(js, separators=(",", ":")).encode("utf-8")
    j += b" " * ((4 - len(j) % 4) % 4)
    binary += b"\0" * ((4 - len(binary) % 4) % 4)
    total = 12 + 8 + len(j) + (8 + len(binary) if binary else 0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(j), 0x4E4F534A))
        f.write(j)
        if binary:
            f.write(struct.pack("<II", len(binary), 0x004E4942))
            f.write(binary)


def export(path, objs, strip="", ao_file=None):
    """glTF export repacked as a .glb whose images point at ../textures/car/<file> (no copies inside); node,
    mesh and material names lose Blender's ".001" suffixes and the `strip` prefix."""
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    d = os.path.join(TMP, "gltf")
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d, exist_ok=True)
    gl = os.path.join(d, "x.gltf")
    bpy.ops.export_scene.gltf(filepath=gl, export_format="GLTF_SEPARATE", use_selection=True, export_animations=False,
                              export_materials="EXPORT", export_yup=True, export_apply=False, export_image_format="AUTO",
                              export_tangents=False)
    js = json.load(open(gl, encoding="utf-8"))
    binpath = os.path.join(d, js["buffers"][0]["uri"]) if js.get("buffers") else None
    binary = open(binpath, "rb").read() if binpath else b""
    for im in js.get("images", []):
        bi = bpy.data.images.get(im.get("name", ""))
        fn = os.path.basename(bi.filepath_raw) if bi is not None and bi.filepath_raw else os.path.basename(im["uri"])
        im["uri"] = "../textures/car/" + fn
        im.pop("bufferView", None)
    tex = None
    for m in js.get("materials", []):
        t0 = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if t0 is not None:
            tex = t0["index"]
    for m in js.get("materials", []):
        nm = re.sub(r"\.\d+$", "", m.get("name", ""))
        if nm in AO_MATS[1:] and ao_file:      # fixed livery: colour factor times the AO texture
            if tex is None:
                js.setdefault("images", []).append({"uri": "../textures/car/" + ao_file, "name": ao_file[:-4]})
                js.setdefault("samplers", []).append({"magFilter": 9729, "minFilter": 9987})
                js.setdefault("textures", []).append({"source": len(js["images"]) - 1, "sampler": len(js["samplers"]) - 1})
                tex = len(js["textures"]) - 1
            pb = m.setdefault("pbrMetallicRoughness", {})
            pb["baseColorFactor"] = [*MAT[nm][0], 1.0]
            pb["baseColorTexture"] = {"index": tex}
    clean = lambda n: re.sub(r"\.\d+$", "", n[len(strip):] if strip and n.startswith(strip) else n).replace("glass_lod", "glass")
    for k in ("materials", "nodes", "meshes"):
        for m in js.get(k, []):
            if "name" in m:
                m["name"] = clean(m["name"])
    if js.get("buffers"):
        js["buffers"] = [{"byteLength": len(binary)}]
    _write_glb(path, js, binary)
    log("  exported %s (%.0f KB, %d nodes, %d images)" % (os.path.basename(path), os.path.getsize(path) / 1024,
                                                         len(js.get("nodes", [])), len(js.get("images", []))))


# ============================================================================================ wheels
# Unit radius, axle along x, outer face towards +x, 0.68 wide (the game's tyre is 0.23 wide at radius 0.34).

WHEELS = ["Wheel_Steel", "Wheel_Alloy5", "Wheel_Multi", "Wheel_Dish", "Wheel_Bus"]


def wheel_part(design, lod=0):
    pt = Part()
    segs = 24 if lod == 0 else 12
    Rr = {"Wheel_Steel": 0.60, "Wheel_Alloy5": 0.66, "Wheel_Multi": 0.68, "Wheel_Dish": 0.64, "Wheel_Bus": 0.62}[design]
    c = (0, 0, 0)
    if lod == 0:
        tyre = [(Rr, -0.31), (0.9, -0.34), (1.0, -0.24), (1.0, 0.24), (0.93, 0.325), (0.8, 0.34), (Rr, 0.3)]
    else:
        tyre = [(Rr, -0.32), (1.0, -0.3), (1.0, 0.3), (Rr, 0.3)]
    pt.revolve(tyre, c, segs, "rubber", out=1.0)
    xf = 0.27                       # the face plane of the wheel
    if lod > 0:
        if design == "Wheel_Bus":
            pt.revolve([(Rr, 0.3), (Rr - 0.06, 0.2), (0.5, 0.13), (0.3, 0.22), (0.17, 0.3), (0, 0.33)], c, segs, "steel", out=1.0)
            return pt
        pt.revolve([(Rr, 0.3), (Rr - 0.06, 0.24 if design != "Wheel_Dish" else 0.08), (0.2, 0.26 if design != "Wheel_Dish" else 0.08),
                    (0, 0.28 if design != "Wheel_Dish" else 0.1)], c, segs, "rim", out=1.0)
        return pt
    # rim lip and barrel, a dark back plate so nothing shows through
    deep = -0.2
    lip = "chrome" if design == "Wheel_Dish" else "rim"
    pt.revolve([(Rr, 0.3), (Rr - 0.025, 0.315), (Rr - 0.05, 0.29)], c, segs, lip, out=1.0)
    pt.revolve([(Rr - 0.05, 0.29), (Rr - 0.085, deep)], c, segs, lip if design == "Wheel_Dish" else "hub", out=1.0)
    pt.revolve([(Rr - 0.085, deep), (0, deep)], c, segs, "hub", out=1.0)
    X = np.array([1.0, 0, 0])

    def spoke(a, r0, r1, w0, w1, x0, x1, th, mat):
        d = np.array([0, math.cos(a), math.sin(a)])
        t = np.cross(X, d)
        p = [d * r0 - t * w0 / 2 + X * x0, d * r0 + t * w0 / 2 + X * x0, d * r1 + t * w1 / 2 + X * x1, d * r1 - t * w1 / 2 + X * x1]
        pt.flat(p, mat, X)
        for i, j in ((1, 2), (3, 0)):
            pt.flat([p[i], p[j], p[j] - X * th, p[i] - X * th], mat, (p[i] + p[j]) * 0.5 - (p[0] + p[2]) * 0.5)

    if design == "Wheel_Bus":
        # a bare pressed-steel commercial wheel (van, bus): a dished disc with eight hand holes, a raised hub
        # with six studs
        dish = [(Rr - 0.05, 0.29), (Rr - 0.09, 0.2), (0.5, 0.13), (0.33, 0.2), (0.3, 0.22)]
        pt.revolve(dish, c, segs, "steel", out=1.0)
        pt.revolve([(0.3, 0.22), (0.3, 0.245), (0.2, 0.255), (0.17, 0.3), (0.12, 0.33), (0.0, 0.335)], c, 12, "steel", out=1.0)
        xat = lambda r: float(np.interp(r, [0.33, 0.5, Rr - 0.09], [0.2, 0.13, 0.2])) + 0.005
        for k in range(8):
            a = 2 * math.pi * (k + 0.5) / 8
            d = np.array([0, math.cos(a), math.sin(a)])
            t = np.cross(X, d)
            q = [d * 0.42 - t * 0.04, d * 0.42 + t * 0.04, d * 0.5 + t * 0.06, d * 0.5 - t * 0.06]
            pt.flat([p + X * xat(np.linalg.norm(p)) for p in q], "hub", X)
        for k in range(6):
            a = 2 * math.pi * k / 6
            d = np.array([0, math.cos(a), math.sin(a)])
            pt.cyl(d * 0.25 + X * 0.245, d * 0.25 + X * 0.29, 0.027, 6, "chrome", cap_b="chrome")
    elif design == "Wheel_Steel":
        # a plain pressed-steel wheel under a full plastic trim with a ring of slots
        pt.revolve([(Rr - 0.05, 0.29), (Rr - 0.1, 0.27), (0.42, 0.285), (0.2, 0.3), (0.0, 0.305)], c, segs, "rim", out=1.0)
        for k in range(10):
            a = 2 * math.pi * k / 10
            d = np.array([0, math.cos(a), math.sin(a)])
            t = np.cross(X, d)
            q = [d * 0.33 - t * 0.035 + X * 0.292, d * 0.33 + t * 0.035 + X * 0.292, d * 0.47 + t * 0.05 + X * 0.283, d * 0.47 - t * 0.05 + X * 0.283]
            pt.flat(q, "hub", X)
        pt.revolve([(0.11, 0.303), (0.09, 0.325), (0, 0.33)], c, 10, "rim", out=1.0)
    elif design == "Wheel_Alloy5":
        for k in range(5):
            spoke(2 * math.pi * k / 5 + 0.3, 0.1, Rr - 0.055, 0.2, 0.13, xf + 0.01, xf + 0.02, 0.07, "rim")
        pt.revolve([(0.2, xf - 0.03), (0.2, xf + 0.012), (0.12, xf + 0.03), (0, xf + 0.035)], c, 10, "rim", out=1.0)
    elif design == "Wheel_Multi":
        for k in range(7):
            a = 2 * math.pi * k / 7
            for da in (-0.1, 0.1):
                spoke(a + da * 0.4, 0.12, Rr - 0.055, 0.055, 0.05, xf + 0.012, xf + 0.02, 0.05, "rim")
                # the pair spreads towards the rim
                pass
        pt.revolve([(0.19, xf - 0.03), (0.19, xf + 0.014), (0.1, xf + 0.03), (0, xf + 0.032)], c, 14, "rim", out=1.0)
    else:
        xd = 0.06
        pt.revolve([(Rr - 0.07, xd + 0.0), (0.2, xd + 0.02)], c, segs, "rim", out=1.0)
        for k in range(6):
            a = 2 * math.pi * k / 6
            d = np.array([0, math.cos(a), math.sin(a)])
            t = np.cross(X, d)
            q = [d * 0.3 - t * 0.05 + X * (xd + 0.022), d * 0.3 + t * 0.05 + X * (xd + 0.022), d * (Rr - 0.13) + t * 0.075 + X * (xd + 0.012),
                 d * (Rr - 0.13) - t * 0.075 + X * (xd + 0.012)]
            pt.flat(q, "hub", X)
        pt.revolve([(0.2, xd - 0.02), (0.2, xd + 0.03), (0.13, xd + 0.05), (0, xd + 0.055)], c, 12, "rim", out=1.0)
        for k in range(12):
            a = 2 * math.pi * (k + 0.5) / 12
            d = np.array([0, math.cos(a), math.sin(a)])
            pt.box(d * (Rr - 0.1) + X * (xd + 0.012), (0.012, 0.03, 0.03), "chrome")
    return pt


def disc_part():
    pt = Part()
    pt.revolve([(0.5, 0.04), (0.5, 0.07), (0.2, 0.07), (0.17, 0.12), (0.0, 0.12)], (0, 0, 0), 16, "disc", out=1.0)
    pt.revolve([(0.5, 0.04), (0.0, 0.04)], (0, 0, 0), 16, "disc", out=-1.0)
    pt.box((0.055, 0.0, 0.42), (0.09, 0.26, 0.1), "hub")
    return pt


def fit_wheels(car, design, prefix="_w_", lod=0):
    """Preview / AO only: four wheels of one design at the style's wheel positions."""
    g = car.g
    obs = []
    me = None
    for sx in (1, -1):
        for z in (g.wz, -g.wzr):
            if me is None:
                ob = make_object(prefix + "wheel", wheel_part(design, lod))
                me = ob.data
            else:
                ob = bpy.data.objects.new(prefix + "wheel", me)
                bpy.context.scene.collection.objects.link(ob)
            ob.location = to_bl((sx * (g.hw - 0.14), g.wr, z))
            ob.scale = (sx * g.wr, g.wr, g.wr)
            obs.append(ob)
    return obs
