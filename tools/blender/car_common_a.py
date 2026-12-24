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
TMP = os.path.join(tempfile.gettempdir(), "md_car_a")   # own folder: other sets export at the same time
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
    # set "a" (tools/blender/car_build_a.py)
    "hothatch": dict(hw=0.88, wz=1.27, wr=0.315, doors=2, len=4.08,
                     shell=[[2.04, 0.31], [2.1, 0.54], [1.94, 0.78], [0.92, 0.92], [-1.76, 0.98], [-2.0, 0.9], [-2.04, 0.33]],
                     glass=[[0.95, 0.91], [0.14, 1.36], [-1.34, 1.38], [-1.82, 0.98]],
                     roof=[[0.19, 1.35], [-1.32, 1.37], [-1.29, 1.44], [0.12, 1.42]]),
    "coupe": dict(hw=0.91, wz=1.3, wr=0.33, doors=2, len=4.4,
                  shell=[[2.2, 0.3], [2.26, 0.52], [2.11, 0.72], [0.68, 0.88], [-1.64, 0.93], [-2.14, 0.86], [-2.2, 0.32]],
                  glass=[[0.72, 0.87], [-0.06, 1.27], [-1.0, 1.28], [-1.4, 0.93]],
                  roof=[[-0.02, 1.26], [-0.98, 1.27], [-0.95, 1.32], [-0.08, 1.31]]),
    "tuner": dict(hw=0.875, wz=1.31, wr=0.325, doors=2, len=4.6,
                  shell=[[2.3, 0.29], [2.36, 0.5], [2.18, 0.7], [0.78, 0.87], [-1.64, 0.94], [-2.22, 0.9], [-2.3, 0.31]],
                  glass=[[0.82, 0.86], [0.0, 1.25], [-0.9, 1.26], [-1.74, 0.94]],
                  roof=[[0.04, 1.24], [-0.88, 1.25], [-0.85, 1.3], [-0.02, 1.29]]),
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
        s.t, s.tag = [], 0      # per face: 1 a cell of the shell, 2 a turned-in edge, 0 anything else (set "a")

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
        s.t.append(s.tag)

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
        s.t.append(s.tag)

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
                # set "a": sculpt(car, zs, P, col) moves the ring points (col: row name -> column); crease {row: (z0, z1)}
                # and crease_z [z, ...] (roof and nose rows only) keep the normals of the two sides apart
                sculpt=None, crease=None, crease_z=(), arch_n=11)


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
        s.rows = s.ALL if lod == 0 else LODROWS[lod]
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
            if s.lod == 2:      # three straight edges: up, across, down, clear of the tyre
                out[m] = np.where(np.abs(dz[m]) <= 0.6 * s.ra, s.g.wr + s.ra * 0.99, out[m])
            else:
                out[m] = s.g.wr + np.sqrt(np.maximum(s.ra ** 2 - dz[m] ** 2, 0))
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
        Y = [lo + (y2 - lo) * 0.10, lo + (y2 - lo) * 0.38, y2, y2 + (ys - y2) * 0.42, y2 + (ys - y2) * 0.76]
        off = [0.0, 0.022, 0.05, 0.085, 0.115]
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
        tw = np.minimum(sp["tw"], 0.3 * xk)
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
        if sp["sculpt"]:
            sp["sculpt"](s, zs, P, {r: i for i, r in enumerate(s.ALL)})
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
        if L == 0:
            zb += list(sp["crease_z"])
        c += [(v, 3) for v in zb if s.zT + 0.0006 < v < s.zN - 0.0006]
        na = {0: sp["arch_n"], 1: 7, 2: 0}[L]
        for a in s.axles:
            if L == 2:
                c += [(a + s.ra * f, 3) for f in (-1.0, -0.56, 0.56, 1.0)]
            for k in range(na):
                c.append((a + s.ra * math.cos(math.pi * k / (na - 1)), 3 if k in (0, na - 1) else 2))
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
        dmin = {0: 0.02, 1: 0.05, 2: 0.22}[L]
        hard = (sp["hard"] or 0.004) if L == 0 else (0.015 if L == 1 else 0.07)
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
        if q is not None and s.lod < 2 and (s.sp["crease"] or len(s.sp["crease_z"])):
            zc = s.zs[i]
            cr = (s.sp["crease"] or {}).get(s.rows[j])
            rc = cr is not None and cr[0] < zc < cr[1]
            sc = s.ALL.index(s.rows[j]) >= s.ALL.index("k") and any(abs(zc - c) < 0.004 for c in s.sp["crease_z"])
            if rc or sc:
                acc = np.zeros(3)
                nz, nr = s.P.shape[:2]
                for a in (i - 1, i):
                    for b in (j - 1, j):
                        if 0 <= a < nz - 1 and 0 <= b < nr - 1 and (not rc or b == q[1]) and (not sc or a == q[0]):
                            acc += s.QN[a, b]
                if abs(s.P[i, j, 0]) < 1e-9:
                    acc[0] = 0.0
                L = np.linalg.norm(acc)
                if L > 1e-9:
                    return acc / L
        if s.sharp is None or q is None or s.rows[j] in s.sp["soft_rows"]:
            return s.N[i, j]
        ref = s.QN[q[0], q[1]]
        L = np.linalg.norm(ref)
        if L < 1e-12:
            return s.N[i, j]
        ref = ref / L
        acc = np.zeros(3)
        nz, nr = s.P.shape[:2]
        for a in (i - 1, i):
            for b in (j - 1, j):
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
        if s.lod > 0:       # coarse arches must not pick up the dark texels just inside the fine ones
            for i, zc in enumerate(s.zs):
                if any(abs(zc - a) < s.ra + 0.10 for a in s.axles):
                    for j, r in enumerate(s.rows):
                        if r in ("s0", "s1", "s2"):
                            s.UV[i, j, 1] = s.rowv["s3"] + 0.02

    def _caps(s):
        """Fan triangles closing the blunt ends: [(apex, p, q, outward z sign)] for the +x half."""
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
        s.borders = []   # ((u,v),(u,v), is_glass) panel borders in the paint atlas, for the shut lines in the AO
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
                if s.sharp is not None or s.sp["crease"] or len(s.sp["crease_z"]):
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
                        if L > 1e-6:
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
                    s.part(c[0]).tag = 1
                    s.part(c[0]).face(ids, c[1])
                    s.part(c[0]).tag = 0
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
                if s.lod > 0:
                    continue
                if A[0] == B[0] and min(zs[A[0]] - zs[A[0] - 1], zs[A[0] + 1] - zs[A[0]]) < 0.006 and not sf:
                    continue   # no turned-in edge where the stations pile up at the corners of the nose and tail
                for (node, mat, group), q in ((c1, q1), (c2, q2)):
                    if sf and not soft(group):
                        continue
                    pt = s.part(node)
                    pt.tag = 2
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
            for pt in s.parts.values():
                pt.tag = 0
            bm = s.sp["bumper_mat"]
            for a, p, q, sg in s._caps():
                s.part("Body").tag = 1      # the blunt ends are cut by pockets like the rest
                bd, uvc = s.part("Body"), tuple(s.UV[0 if sg < 0 else -1, len(R) // 2])
                bd.flat([a * m, p * m, q * m], bm, (0, 0, sg), uvc)
                for q_ in bd.f[-1]:      # the sheet is a few mm tall and leans: shade it as part of the bumper's face
                    bd.n[q_] = np.array([0, 0, sg], float)
                s.part("Body").tag = 0
        if s.lod < 2:
            s.wells()
        else:           # far model: one dark sheet behind each wheel, so the sky does not show over the tyre
            for sx in (1, -1):
                for a in s.axles:
                    x, y0, y1, w = sx * (s.g.hw - 0.30), float(s.lo(a)), s.g.wr + s.ra, s.ra + 0.28
                    s.part("Body").flat([(x, y0, a - w), (x, y0, a + w), (x, y1, a + w), (x, y1, a - w)], "trim_black", (sx, 0, 0))
        if s.lod == 0:  # sheets across the shut lines: without them daylight shows right through the car, dead level
            pt = s.part("Body")
            for z0, z1, yt in ((s.zf_b - 0.02, s.zN - 0.16, s.sp["bump_f"] + 0.03), (s.zT + 0.16, s.zr_b + 0.02, s.sp["bump_r"] + 0.03)):
                yb = max(float(s.lo(z0)), float(s.lo(z1))) + 0.03
                pt.flat([(0, yb, z0), (0, yb, z1), (0, yt, z1), (0, yt, z0)], "trim_black", (1, 0, 0))
            for d in s.doors:
                x = d["lr"] * (s.g.hw - 0.13)
                y = float(s.lo(0.0))
                pt.flat([(x, y + 0.03, d["z0"]), (x, y + 0.03, d["z1"]), (x, y + 0.145, d["z1"]), (x, y + 0.145, d["z0"])], "trim_black", (d["lr"], 0, 0))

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
              wall=False, push=None):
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
                    G[iu, iv] = hit[0] + hit[1] * (hb if edge else off) if push is None or s.lod else \
                        hit[0] + np.array(push, float) * np.array([sd, 1, 1.0])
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
                    ha, hb_ = H[a] - NN[a] * 0.004, H[b] - NN[b] * 0.004
                    if push is not None:       # a piece standing inside a pocket: its sides run on inwards
                        pin = _nrm(np.array(push, float) * np.array([sd, 1, 1.0])) * 0.02
                        ha, hb_ = G[a] + pin, G[b] + pin
                    pt.flat([G[a], G[b], hb_, ha], wm, (G[a] + G[b]) * 0.5 - cen, uv)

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
                    v0, f0 = len(pt.v), len(pt.f)
                    pt.cyl(b + np.array([0, 0, 0.05]), b, r * 0.45, segs, "trim_black", r2=r * 0.86, cap_a="trim_black")
                    for q in range(v0, len(pt.v)):      # the bore faces inwards and back
                        pt.n[q] = -pt.n[q]
                    for q in range(f0, len(pt.f)):
                        pt.f[q] = pt.f[q][::-1]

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
        # behind zA the cabin narrows between the rear wheel arches: xi is just inside their liners, yt just over them
        zA, xi, yt = -g.wzr + s.ra + 0.012, g.hw - sp["well"] - 0.012, g.wr + s.ra + 0.012
        nar = zr < zA - 0.02
        wa = float(s.hwz(zA)) - 0.07
        if nar:
            pt.flat([(-wf, fl, zf), (wf, fl, zf), (wa, fl, zA), (-wa, fl, zA)], M, up)
            pt.flat([(-xi, fl, zA), (xi, fl, zA), (xi, fl, zr), (-xi, fl, zr)], M, up)
        else:
            pt.flat([(-wf, fl, zf), (wf, fl, zf), (wr_, fl, zr), (-wr_, fl, zr)], M, up)
        pt.flat([(-wf, fl, zf), (wf, fl, zf), (wf, yb_f, zf), (-wf, yb_f, zf)], M, (0, 0, -1))
        if nar:
            pt.flat([(-xi, fl, zr), (xi, fl, zr), (xi, yt, zr), (-xi, yt, zr)], M, (0, 0, 1))
            if yb_r > yt + 0.01:
                pt.flat([(-wr_, yt, zr), (wr_, yt, zr), (wr_, yb_r, zr), (-wr_, yb_r, zr)], M, (0, 0, 1))
        else:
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
        if nar:
            if cur - zA > 0.02:
                spans.append((cur, zA))
            for sx in (1, -1):
                pt.flat([(sx * xi, fl, zA), (sx * wa, fl, zA), (sx * wa, yt, zA), (sx * xi, yt, zA)], M, (0, 0, 1))
                pt.flat([(sx * xi, fl, zA), (sx * xi, fl, zr), (sx * xi, yt, zr), (sx * xi, yt, zA)], M, (-sx, 0, 0))
                pt.flat([(sx * xi, yt, zA), (sx * wa, yt, zA), (sx * wr_, yt, zr), (sx * xi, yt, zr)], M, up)
                if min(yb_r, s.ys_at(zA) - 0.03) > yt + 0.01:
                    pt.flat([(sx * wa, yt, zA), (sx * wr_, yt, zr), (sx * wr_, yb_r, zr), (sx * wa, s.ys_at(zA) - 0.03, zA)], M, (-sx, 0, 0))
        elif cur - zr > 0.02:
            spans.append((cur, zr))
        for a, b in spans:
            for sx in (1, -1):
                xa, xb = sx * (float(s.hwz(a)) - 0.07), sx * (float(s.hwz(b)) - 0.07)
                pt.flat([(xa, fl, a), (xb, fl, b), (xb, s.ys_at(b) - 0.03, b), (xa, s.ys_at(a) - 0.03, a)], M, (-sx, 0, 0))
        # dashboard: a moulded section right across, binnacle, centre stack, console, wheel, pedals' box
        T = "trim_black"
        yd = yb_f + 0.01
        prof = [(zf, yd - 0.02), (zf - 0.10, yd + 0.012), (zf - 0.22, yd + 0.01), (zf - 0.31, yd - 0.025), (zf - 0.335, yd - 0.075),
                (zf - 0.30, yd - 0.15), (zf - 0.24, yd - 0.27), (zf - 0.05, yd - 0.29)]
        pt.loft([[(x, y, zz) for zz, y in prof] for x in (-(wf - 0.02), wf - 0.02)], M, 40)
        xw = wheel_side * abs(hip[0])
        X, Y, Z = np.eye(3)
        back = _nrm(np.array([0, 0.35, -0.94]))
        upb = np.cross(X, back) * -1
        upb = upb if upb[1] > 0 else -upb
        pt.rbox((xw, yd + 0.03, zf - 0.21), (X, Y, Z), (0.36, 0.09, 0.20), 0.03, M)
        pt.rbox((xw, yd + 0.022, zf - 0.318), (X, upb, back), (0.27, 0.075, 0.012), 0.004, T)
        pt.rbox((0, yd - 0.02, zf - 0.325), (X, upb, back), (0.25, 0.13, 0.03), 0.008, T)
        pt.rbox((0, yd - 0.17, zf - 0.30), (X, upb, back), (0.23, 0.16, 0.05), 0.012, T)
        for x in (-wf + 0.13, wf - 0.13, 0.20 * -wheel_side + 0.0):
            pt.rbox((x, yd - 0.05, zf - 0.332), (X, upb, back), (0.13, 0.05, 0.02), 0.006, T)
        zc0, zc1 = zf - 0.28, hip[2] - 0.12
        ycon = min(hip[1] - 0.02, fl + 0.24)
        pt.rbox((0, (fl + ycon) * 0.5, (zc0 + zc1) * 0.5), (X, Y, Z), (0.20, ycon - fl, zc0 - zc1), 0.03, M)
        zg = hip[2] + 0.36
        pt.cyl((0, ycon - 0.01, zg), (0, ycon + 0.11, zg - 0.015), 0.008, 5, "chrome")
        pt.blob((0, ycon + 0.125, zg - 0.017), (0.024, 0.026, 0.024), T, segs=6, rings=4)
        pt.beam((0.05, ycon + 0.005, zg - 0.16), (0.05, ycon + 0.05, zg - 0.30), 0.025, 0.025, T)
        ax = _nrm(np.array([0, 0.42, -0.9]))
        wc = np.array([xw, yd - 0.03, zf - 0.46])
        rr = _nrm(np.cross(ax, (1, 0, 0)))
        R, r = 0.178, 0.016
        ring = []
        for k in range(16):
            t = 2 * math.pi * k / 16
            d = np.array([1, 0, 0]) * math.cos(t) + rr * math.sin(t)
            ring.append([pt.vert(wc + d * (R + r * c1) + ax * r * c2, _nrm(d * c1 + ax * c2)) for c1, c2 in ((1, 0), (0, 1), (-1, 0), (0, -1))])
        for k in range(16):
            for q in range(4):
                pt.face([ring[k][q], ring[k][(q + 1) % 4], ring[(k + 1) % 16][(q + 1) % 4], ring[(k + 1) % 16][q]], T)
        pt.beam(wc - ax * 0.02, wc - ax * 0.24, 0.07, 0.07, T)
        rup = rr if rr[1] > 0 else -rr
        pt.rbox(wc + ax * 0.0, (X, rup, ax), (0.13, 0.10, 0.045), 0.02, T)
        for d in (X, -X, -rup):
            pt.beam(wc + d * 0.05, wc + d * R, 0.03, 0.014, T, ax)
        # rear-view mirror
        zm_ = z["hdr_f"] + 0.10
        ym_ = float(s.hi(zm_)) - 0.10
        pt.rbox((0, ym_, zm_), (X, Y, Z), (0.22, 0.06, 0.03), 0.012, T)
        pt.beam((0, ym_ + 0.02, zm_), (0, ym_ + 0.09, zm_ + 0.01), 0.02, 0.02, T)

        # seats: padded cushions with side bolsters in the darker cloth
        def seat(h, w=0.47, low=False):
            b = _nrm(np.array([0, 1, -0.30]))
            f = np.cross(X, b)
            f = f if f[2] > 0 else -f
            tc = _nrm(np.array([0, 0.12, 1.0]))
            tu = np.cross(tc, X)
            tu = tu if tu[1] > 0 else -tu
            top = h[1] - 0.06
            pt.rbox((h[0], (fl + top - 0.12) * 0.5, h[2] + 0.09), (X, Y, Z), (w - 0.10, max(top - 0.12 - fl, 0.04), 0.42), 0.02, T)
            pt.rbox((h[0], top - 0.05, h[2] + 0.10), (X, tu, tc), (w - 0.11, 0.13, 0.50), 0.035, M)
            hb = 0.40 if low else 0.56
            bc = np.array([h[0], top + 0.02, h[2] - 0.15]) + b * hb * 0.5
            pt.rbox(bc, (X, b, f), (w - 0.13, hb, 0.10), 0.035, M, taper=(0.82, 0.8))
            if not low:
                for sg in (-1, 1):
                    pt.rbox((h[0] + sg * (w * 0.5 - 0.045), top - 0.03, h[2] + 0.09), (X, tu, tc), (0.085, 0.16, 0.46), 0.03, T)
                    pt.rbox(bc + X * sg * (w * 0.5 - 0.06) - b * 0.05 + f * 0.03, (X, b, f), (0.085, hb * 0.78, 0.13), 0.03, T, taper=(0.7, 0.7))
                    pt.cyl(bc + b * hb * 0.48 + X * sg * 0.05, bc + b * (hb * 0.5 + 0.08) + X * sg * 0.05, 0.006, 4, "chrome")
                pt.rbox(bc + b * (hb * 0.5 + 0.10) + f * 0.005, (X, b, f), (0.25, 0.15, 0.085), 0.03, M, taper=(0.85, 0.8))
        seat(g.seat(-1.0))
        seat(g.seat(1.0))
        if seats >= 4:
            for lr in (-1.0, 1.0):
                h = g.seat(lr, True)
                h[2] = max(h[2], zr + 0.34)
                w = min(0.52, xi - 0.04) if nar else 0.52
                h[0] = lr * (xi - 0.5 * w + 0.02 if nar else min(abs(h[0]), wr_ - 0.27))
                seat(h, w, rear_low)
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
            ya = hip[1] + 0.12
            hit = s.proj("side", 0.5 * (d["z0"] + d["z1"]), ya, sx)
            if hit is not None:
                xi = hit[0][0] - sx * 0.075
                L_ = d["z1"] - d["z0"]
                dp.rbox((xi - sx * 0.01, ya, d["z0"] + 0.45 * L_), np.eye(3), (0.07, 0.05, 0.5 * L_), 0.018, "trim_black")
                lowx = [abs(h[0][0]) for h in (s.proj("side", d["z0"] + q * L_, ya - 0.24 + e, sx) for q in (0.3, 0.55, 0.8) for e in (-0.05, 0.05)) if h]
                if lowx:
                    dp.rbox((sx * (min(lowx) - 0.075), ya - 0.24, d["z0"] + 0.55 * L_), np.eye(3), (0.05, 0.10, 0.6 * L_), 0.018, "trim_black")
                dp.rbox((xi, ya + 0.10, d["z0"] + 0.72 * L_), np.eye(3), (0.03, 0.025, 0.10), 0.008, "chrome")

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
    # single black specks (a texel that landed inside a neighbouring part) go before the blur would spread them
    med = np.median(np.stack([np.roll(np.roll(ao, dy, 0), dx, 1) for dy in range(-4, 5, 2) for dx in range(-4, 5, 2)]), axis=0)
    ao = np.where(ao < med - 0.25, med, ao).astype(np.float32)
    # soften the noise, then keep the paint bright: AO only ever takes off part of the light
    k = np.array([1, 4, 6, 4, 1], np.float32) / 16
    for ax in (0, 1):
        ao = sum(np.roll(ao, d - 2, ax) * k[d] for d in range(5))
    t = floor + (1.0 - floor) * np.clip(ao * gain, 0, 1) ** gamma
    # shut lines
    width, line = line, np.zeros((H, W), np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    for (u0, v0), (u1, v1), gl in car.borders:
        a0, b0 = np.array([u0 * W, v0 * H]), np.array([u1 * W, v1 * H])
        x0, x1 = int(max(0, min(a0[0], b0[0]) - 4)), int(min(W, max(a0[0], b0[0]) + 5))
        y0, y1 = int(max(0, min(a0[1], b0[1]) - 4)), int(min(H, max(a0[1], b0[1]) + 5))
        if x1 <= x0 or y1 <= y0:
            continue
        px, py = xx[y0:y1, x0:x1] + 0.5, yy[y0:y1, x0:x1] + 0.5
        d = b0 - a0
        if gl and float(d @ d) < 1.0:      # stray crumbs of a cut outline: a lone dark dot in the paint
            continue
        L2 = max(float(d @ d), 1e-9)
        tt = np.clip(((px - a0[0]) * d[0] + (py - a0[1]) * d[1]) / L2, 0, 1)
        dist_ = np.hypot(px - (a0[0] + tt * d[0]), py - (a0[1] + tt * d[1]))
        v = np.clip(1.6 * width - dist_, 0, 1) * (0.4 if gl else 0.6)
        line[y0:y1, x0:x1] = np.maximum(line[y0:y1, x0:x1], v)
    t = t * (1 - line)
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


# ============================================================================================ set "a" additions
# Solids with crease-angle normals, padded boxes, pockets cut into the shell, lips round the nose and tail.

def _solid(s, V, F, mat, angle=35, uv=WHITE):
    """A closed mesh (points, faces as index lists, any consistent winding): turned outwards by its signed volume;
    corners average the faces within `angle` degrees. mat may be a list, one per face."""
    V = [np.array(p, float) for p in V]
    fn, ar = [], []
    vol = 0.0
    o = np.mean(V, 0)
    for f in F:
        n = np.zeros(3)
        for k in range(1, len(f) - 1):
            c = np.cross(V[f[k]] - V[f[0]], V[f[k + 1]] - V[f[0]])
            n += c
            vol += np.dot(V[f[0]] - o, c)
        fn.append(n)
    sg = 1.0 if vol >= 0 else -1.0
    fn = [n * sg for n in fn]
    un = [_nrm(n) for n in fn]
    at = {}
    for i, f in enumerate(F):
        for v in f:
            at.setdefault(v, []).append(i)
    lim = math.cos(math.radians(angle))
    cache = {}
    for i, f in enumerate(F):
        if np.linalg.norm(fn[i]) < 1e-12:
            continue
        ids = []
        for v in f:
            n = _nrm(sum(fn[q] for q in at[v] if np.dot(un[q], un[i]) >= lim))
            key = (v,) + tuple(np.round(n, 3))
            if key not in cache:
                cache[key] = s.vert(V[v], n, uv)
            ids.append(cache[key])
        s.f.append(tuple(ids if sg > 0 else ids[::-1]))
        s.m.append(mat[i] if isinstance(mat, list) else mat)
        s.t.append(0)


def _loft(s, rings, mat, angle=35, caps=True, uv=WHITE, capmat=None):
    m = len(rings[0])
    V = [p for r in rings for p in r]
    F, M = [], []
    for i in range(len(rings) - 1):
        for k in range(m):
            k2 = (k + 1) % m
            F.append([i * m + k, i * m + k2, (i + 1) * m + k2, (i + 1) * m + k])
            M.append(mat)
    if caps:
        F.append([k for k in range(m)][::-1])
        F.append([(len(rings) - 1) * m + k for k in range(m)])
        M += [capmat or mat] * 2
    _solid(s, V, F, M, angle, uv)


def _rbox(s, c, axes, size, r, mat, taper=None, uv=WHITE):
    """A box with softened edges: 24 points that keep their face's normal, so the bevels shade round. taper =
    (x, z) scale of the +y end."""
    c = np.array(c, float)
    ax = [np.array(a, float) for a in axes]
    h = np.array(size, float) * 0.5
    r = min(r, 0.49 * min(size))
    ids = {}

    def pos(q):
        q = np.array(q, float)
        if taper:
            t = (q[1] + h[1]) / (2 * h[1])
            q[0] *= 1 + (taper[0] - 1) * t
            q[2] *= 1 + (taper[1] - 1) * t
        return c + ax[0] * q[0] + ax[1] * q[1] + ax[2] * q[2]
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for a in range(3):
                    q = [sx * (h[0] - r), sy * (h[1] - r), sz * (h[2] - r)]
                    q[a] = (sx, sy, sz)[a] * h[a]
                    n = ax[a] * (sx, sy, sz)[a]
                    ids[sx, sy, sz, a] = s.vert(pos(q), n, uv)
    S = (-1, 1)
    for a in range(3):
        b, d = (a + 1) % 3, (a + 2) % 3
        for sg in S:
            k = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                t = [0, 0, 0]
                t[a], t[b], t[d] = sg, u, v
                k.append(ids[t[0], t[1], t[2], a])
            s.face(k, mat, ax[a] * sg)
        for u in S:          # the edge along axis a, between faces b and d
            for v in S:
                k = []
                for sg, face in ((-1, b), (1, b), (1, d), (-1, d)):
                    t = [0, 0, 0]
                    t[a], t[b], t[d] = sg, u, v
                    k.append(ids[t[0], t[1], t[2], face])
                s.face(k, mat, ax[b] * u + ax[d] * v)
    for sx in S:
        for sy in S:
            for sz in S:
                s.face([ids[sx, sy, sz, a] for a in range(3)], mat, ax[0] * sx + ax[1] * sy + ax[2] * sz)


Part.solid, Part.loft, Part.rbox = _solid, _loft, _rbox

VIEW = {"front": (0, 1, 2, 1.0), "rear": (0, 1, 2, -1.0), "side": (2, 1, 0, None), "top": (0, 2, 1, 1.0)}


def _clip(poly, Q, tags):
    """Cut a convex polygon [(2d, vertex id)] along the edges of the convex polygon Q (anticlockwise).
    -> (outside pieces, inside piece). `mk(a, b, t)` makes the cut vertex."""
    out = []
    ins = poly
    for k in range(len(Q)):
        a, b = Q[k], Q[(k + 1) % len(Q)]
        e = b - a
        L = np.linalg.norm(e)
        if L < 1e-9:
            continue
        d = [float(e[0] * (p[0][1] - a[1]) - e[1] * (p[0][0] - a[0])) / L for p in ins]
        d = [0.0 if abs(x) < 1e-7 else x for x in d]
        if min(d) >= 0:
            continue
        if max(d) <= 0:
            return None, None
        pi, po = [], []
        n = len(ins)
        for i in range(n):
            j = (i + 1) % n
            if d[i] >= 0:
                pi.append(ins[i])
            if d[i] <= 0:
                po.append(ins[i])
            if d[i] * d[j] < 0:
                c = tags(ins[i], ins[j], d[i] / (d[i] - d[j]))
                pi.append(c)
                po.append(c)
        out.append(po)
        ins = pi
    return out, ins


def pocket(s, view, top, bot, push, floor=("Body", "trim_black"), wall="trim_black", both=True, zlim=None, sx=1, lodn=2,
           back=False, minn=None, far=None):
    """A hole cut through the painted shell between two polylines of equal length (view-plane coordinates), with walls
    and a floor `push` (x mirrored) behind the surface: lamps, intakes, vents. The far models get a flat patch of the
    floor's material instead."""
    if s.lod == 2 and far is None:
        return
    if s.lod > 0:            # far models: the same outline cut flush, only the colour changes (LOD2: one material, `far`)
        push = (0, 0, 0)
        if s.lod == 2:
            floor = far
            if len(top) > 3:
                top, bot = [top[0], top[-1]], [bot[0], bot[-1]]
    if minn is None:         # the nose and tail hold nothing but skin there, however steep; sides and tops need facing cells
        minn = -2.0 if view in ("front", "rear") else 0.05
    a0, a1, an, sgn = VIEW[view]
    push = np.array(push, float)
    for sd in ((1, -1) if both else (sx,)):
        mir = sd if view != "side" else 1
        T = [np.array([p[0] * mir, p[1]], float) for p in top]
        B = [np.array([p[0] * mir, p[1]], float) for p in bot]
        quads = []
        for i in range(len(T) - 1):
            q = [T[i], T[i + 1], B[i + 1], B[i]]
            ed = [True, i == len(T) - 2, True, i == 0]      # which edges are outline
            q2, e2 = [], []
            for k in range(4):
                if np.linalg.norm(q[(k + 1) % 4] - q[k]) > 1e-6:
                    q2.append(q[k])
                    e2.append(ed[k])
            q, ed = q2, e2
            A = sum(q[k][0] * q[(k + 1) % len(q)][1] - q[(k + 1) % len(q)][0] * q[k][1] for k in range(len(q)))
            if A < 0:
                q = q[::-1]
                ed = [ed[(len(q) - 2 - k) % len(q)] for k in range(len(q))]
            quads.append((q, ed))
        pu = push * np.array([sd, 1, 1.0])
        view_n = np.zeros(3)
        view_n[an] = sgn if sgn else sd
        fl = s.part(floor[0])
        for node, pt in list(s.parts.items()):
            F, M, TG = [], [], []
            P2 = lambda i: np.array([pt.v[i][a0], pt.v[i][a1]])
            src = list(zip(pt.f, pt.m, pt.t))
            newf = []
            for f, m, tg in src:
                keep = tg == 0
                if not keep:
                    P3 = [pt.v[i] for i in f]
                    cen = sum(P3) / len(P3)
                    g = np.cross(P3[2] - P3[0], P3[3 % len(P3)] - P3[1])
                    if zlim and not (zlim[0] < cen[2] < zlim[1]):
                        keep = True
                    elif view == "side" and cen[0] * sd < 0:
                        keep = True
                    elif tg == 1 and np.dot(_nrm(g), view_n) < minn:
                        keep = True
                if keep:
                    F.append(f), M.append(m), TG.append(tg)
                    continue
                if tg == 2:
                    c2 = np.array([cen[a0], cen[a1]])
                    hit = any(all((q[(k + 1) % len(q)] - q[k])[0] * (c2 - q[k])[1] - (q[(k + 1) % len(q)] - q[k])[1] * (c2 - q[k])[0] > 0
                                  for k in range(len(q))) for q, _ in quads)
                    if not hit:
                        F.append(f), M.append(m), TG.append(tg)
                    continue
                cache = {}

                def mk(a, b, t):
                    i, j = a[1], b[1]
                    key = (min(i, j), max(i, j), round(t if i < j else 1 - t, 6))
                    if key not in cache:
                        cache[key] = pt.vert(pt.v[i] + (pt.v[j] - pt.v[i]) * t, _nrm(pt.n[i] + (pt.n[j] - pt.n[i]) * t),
                                             tuple(np.array(pt.uv[i]) + (np.array(pt.uv[j]) - np.array(pt.uv[i])) * t))
                    return (a[0] + (b[0] - a[0]) * t, cache[key])
                pieces = [[(P2(i), i) for i in f]]
                for q, ed in quads:
                    nxt = []
                    for pc in pieces:
                        o, ins = _clip(pc, q, mk)
                        if ins is None or len(ins) < 3:
                            nxt.append(pc)
                            continue
                        if view in ("front", "rear"):      # skin further along the car, hidden behind the face: leave it whole
                            cc = sum(pt.v[i] for _, i in ins) / len(ins)
                            vis = s.proj(view, cc[0], cc[1])
                            if vis is not None and abs(vis[0][2] - cc[2]) > 0.05:
                                nxt.append(pc)
                                continue
                        nxt += [x for x in o if len(x) >= 3]
                        # the piece inside: pushed in as the floor, with walls along the outline
                        ids = [fl.vert(pt.v[i] + pu, pt.n[i], WHITE if floor[1] != "paint" else pt.uv[i]) for _, i in ins]
                        newf.append((tuple(ids), floor[1]))
                        qc = sum(q) / len(q)
                        for k in range(len(q)):
                            if not ed[k]:
                                continue
                            a, b = q[k], q[(k + 1) % len(q)]
                            e = b - a
                            L = np.linalg.norm(e)
                            on = lambda p: abs(e[0] * (p[1] - a[1]) - e[1] * (p[0] - a[0])) / L < 2e-6
                            for i in range(len(ins)):
                                u, v = ins[i], ins[(i + 1) % len(ins)]
                                if on(u[0]) and on(v[0]) and np.linalg.norm(u[0] - v[0]) > 1e-5:
                                    inw = np.array([-e[1], e[0]]) / L
                                    r = np.zeros(3)
                                    r[a0], r[a1] = inw
                                    pa, pb = pt.v[u[1]], pt.v[v[1]]
                                    if s.lod == 0:
                                        fl.flat([pa, pb, pb + pu, pa + pu], wall, r)
                                    if sd == 1:
                                        s.borders.append((tuple(pt.uv[u[1]]), tuple(pt.uv[v[1]]), True))
                    pieces = nxt
                if len(pieces) == 1 and len(pieces[0]) == len(f) and all(x[1] == y for x, y in zip(pieces[0], f)):
                    F.append(f), M.append(m), TG.append(tg)
                else:
                    for pc in pieces:
                        ar = sum(pc[k][0][0] * pc[(k + 1) % len(pc)][0][1] - pc[(k + 1) % len(pc)][0][0] * pc[k][0][1] for k in range(len(pc)))
                        if abs(ar) > 1e-8:
                            F.append(tuple(x[1] for x in pc)), M.append(m), TG.append(tg)
            # faces the walls added to this very part while it was being read
            extra = len(pt.f) - len(src)
            if extra > 0:
                F += pt.f[-extra:]
                M += pt.m[-extra:]
                TG += pt.t[-extra:]
            pt.f, pt.m, pt.t = F, M, TG
            for ids, mt in newf:
                fl.f.append(ids)
                fl.m.append(mt)
                fl.t.append(0)
        if back:
            s.patch(floor[0], floor[1], view, top, bot, n=6, m=1, both=False, sx=sd, push=push * 1.04)


def lip(s, node, mat, y, out, th, end, ang=(-75, 75), n=18, inset=0.03, zc=None, drop=0.0, up=0.0, lift=None):
    """A blade round the nose (end = 1) or tail (-1) at height y (or y(angle)): a splitter or a valance edge."""
    if s.lod == 2:
        return
    if s.lod == 1:
        n = max(6, n // 3)
    g = s.g
    zc = zc if zc is not None else (g.wz - 0.25) * end
    rings = []
    for a in np.linspace(ang[0], ang[1], n + 1):
        t = math.radians(a)
        yy = y(a) if callable(y) else y
        d = np.array([math.sin(t), 0, math.cos(t) * end])
        o = np.array([0, yy, zc]) + d * 4.0
        loc, nr, _, _ = s.bvh.ray_cast(Vector(o), Vector(-d))
        if loc is None or np.dot(np.array(loc) - np.array([0, yy, zc]), d) < 0.1:
            continue        # through the open wheel arch: the ray would land on the far side of the car
        p = np.array(loc)
        nn = np.array(nr)
        nn = nn if np.dot(nn, d) > 0 else -nn
        h = _nrm(np.array([nn[0], 0, nn[2]]) + d * 0.6)
        u = np.array([0, 1.0, 0])
        w = out * (lift(a) if lift else 1.0)
        q0, q1 = p - h * inset, p + h * w
        rings.append([q0 - u * th * 0.5, q1 - u * (th * 0.5 + drop), q1 + u * (th * 0.35 + up - drop), q0 + u * th * 0.5])
    if len(rings) > 1:
        s.part(node).loft(rings, mat, 30)


def arch_lip(s, mat="paint", out=0.016, w=0.05, inset=0.03, a0=-4, n=16):
    """A rolled lip round each wheel arch, standing `out` proud of the wing."""
    if s.lod > 0:
        return
    for sx in (1, -1):
        for az in s.axles:
            rings = []
            for k in range(n + 1):
                t = math.radians(a0 + (180 - 2 * a0) * k / n)
                d = np.array([0, math.sin(t), math.cos(t)])
                c = np.array([0, s.g.wr, az])
                pts = []
                for r in (s.ra + 0.006, s.ra + w):
                    q = c + d * r
                    hit = s.proj("side", q[2], q[1], sx)
                    if hit is None:
                        break
                    pts.append(hit[0])
                if len(pts) < 2:
                    continue
                e = np.array([sx, 0, 0.0])
                fade = min(1.0, 0.35 + math.sin(max(t, 0)) * 1.3) if 0 < t < math.pi else 0.35
                i0 = c + d * (s.ra + 0.002)
                i0[0] = pts[0][0]
                rings.append([i0 - e * inset, i0 + e * out * fade, pts[0] * 0.55 + pts[1] * 0.45 + e * out * 0.9 * fade, pts[1] - e * 0.002])
            if len(rings) > 1:
                s.part("Body").loft(rings, mat, 40)


def skirt(s, mat="trim_black", y0=0.17, y1=0.25, out=0.03, n=8, kick=0.0):
    """A side skirt blade between the arches; kick lifts its back end into a fin."""
    if s.lod == 2:
        return
    za, zb = -s.g.wzr + s.ra + 0.02, s.g.wz - s.ra - 0.02
    if s.lod == 1:
        n = 2
    for sx in (1, -1):
        rings = []
        for k in range(n + 1):
            u = k / n
            zz = za + (zb - za) * u
            x = float(np.interp(zz, s.zs, s.P[:, s.rows.index("s1"), 0]))
            o = out * (0.55 + 0.45 * min(1, 5 * min(u, 1 - u) + 0.2))
            yk = y1 + kick * max(0.0, 1 - u * 5)
            hk = s.proj("side", zz, yk, sx)
            xt = max(x + 0.006, (abs(hk[0][0]) if hk is not None else x) + 0.006)
            o = max(o, xt - x + 0.004)
            rings.append([(sx * (x - 0.06), y0, zz), (sx * (x + o), y0 + 0.012, zz), (sx * (x + o), y0 + 0.032, zz), (sx * xt, yk, zz), (sx * (x - 0.06), yk, zz)])
        s.part("Body").loft(rings, mat, 30)


def mirrors2(s, mat="paint", y_up=0.05, size=(0.19, 0.115, 0.10), foot="trim_black", rake=0.35):
    """Door mirrors: a wedge-shaped shell with the glass set in its back, on a thin arm."""
    if s.lod == 2:
        return
    for d in s.doors:
        if d["rear"]:
            continue
        sx = 1 if d["lr"] > 0 else -1
        z = d["z1"] - s.sp["sail"] * 0.55
        hit = s.proj("side", z, s.ys_at(z) + y_up, sx)
        if hit is None:
            continue
        p = hit[0]
        pt = s.part(d["node"])
        w, h, dep = size
        c = p + np.array([sx * (0.045 + w * 0.5), 0.035, -0.02])
        if s.lod == 1:
            pt.box(c, (w, h * 0.9, dep * 0.8), mat, skip=((0, -sx),))
            continue
        pt.beam(p + np.array([-sx * 0.02, -0.005, 0.0]), c + np.array([-sx * w * 0.2, -h * 0.42, 0]), 0.05, 0.022, foot)
        rings = []
        for f, zz in ((1.0, -dep * 0.5), (1.03, -dep * 0.15), (0.86, dep * 0.3), (0.45, dep * 0.52)):
            ring = []
            for a, b in ((-1, -0.55), (-0.8, -1), (0.75, -0.9), (1, -0.4), (0.92, 0.55), (0.55, 1), (-0.8, 0.9), (-1, 0.6)):
                ring.append(c + np.array([sx * (a * w * 0.5 * f - (1 - f) * w * rake * 0.5), b * h * 0.5 * f, zz - (a + 1) * 0.012]))
            rings.append(ring)
        pt.loft(rings, mat, 50, capmat=mat)
        bk = [q + np.array([0, 0, -0.0015]) for q in rings[0]]
        cc = np.mean(bk, 0)
        pt.f.append(tuple(pt.vert(cc + (q - cc) * 0.88, (0, 0, -1)) for q in (bk if sx < 0 else bk[::-1])))
        pt.m.append("chrome")
        pt.t.append(0)


def handles2(s, mat="paint", dy=-0.085):
    if s.lod != 0:
        return
    for d in s.doors:
        sx = 1 if d["lr"] > 0 else -1
        z = d["z0"] + 0.15
        y = s.ys_at(z) + dy
        hit = s.proj("side", z, y, sx)
        if hit is None:
            continue
        s.patch(d["node"], "trim_black", "side", [(z - 0.075, y + 0.018), (z, y + 0.026), (z + 0.075, y + 0.018)],
                [(z - 0.075, y - 0.018), (z, y - 0.026), (z + 0.075, y - 0.018)], n=2, off=0.002, both=False, sx=sx)
        u = _nrm(np.array([0, 1, 0]) - hit[1] * hit[1][1])
        s.part(d["node"]).rbox(hit[0] + hit[1] * 0.016 + u * 0.006, (hit[1], u, np.array([0, 0, 1.0])), (0.018, 0.026, 0.17), 0.007, mat)


Car.pocket, Car.lip, Car.arch_lip, Car.skirt, Car.mirrors2, Car.handles2 = pocket, lip, arch_lip, skirt, mirrors2, handles2


def wheel_a(design, lod=0):
    """Set "a" wheels (same unit size as wheel_part): Wheel_Vane (five broad pairs with a notch), Wheel_Turbine
    (nine swept blades), Wheel_Mesh (crossed spokes)."""
    pt = Part()
    segs = 28 if lod == 0 else 12
    Rr = 0.70
    c = (0, 0, 0)
    X = np.array([1.0, 0, 0])
    rim = {"Wheel_Vane": "rim_dark", "Wheel_Turbine": "rim", "Wheel_Mesh": "rim_gold"}[design]
    if lod:
        pt.revolve([(Rr, -0.32), (1.0, -0.3), (1.0, 0.3), (Rr, 0.3)], c, segs, "rubber")
        pt.revolve([(Rr, 0.3), (Rr - 0.06, 0.24)], c, segs, rim)
        pt.revolve([(Rr - 0.06, 0.2), (0.2, 0.2), (0, 0.24)], c, segs, "hub")
        k = 5 if design != "Wheel_Turbine" else 6
        for i in range(k):
            a = 2 * math.pi * i / k
            d = np.array([0, math.cos(a), math.sin(a)])
            t = np.cross(X, d)
            w = 0.11
            pt.flat([d * 0.05 - t * w + X * 0.25, d * 0.05 + t * w + X * 0.25, d * (Rr - 0.05) + t * w + X * 0.25, d * (Rr - 0.05) - t * w + X * 0.25], rim, X)
        return pt
    pt.revolve([(Rr, -0.31), (0.92, -0.34), (0.985, -0.30), (1.0, -0.22), (1.0, 0.22), (0.985, 0.30), (0.93, 0.335), (0.8, 0.345), (Rr, 0.3)], c, segs, "rubber")
    pt.revolve([(Rr, 0.3), (Rr - 0.02, 0.318), (Rr - 0.045, 0.30)], c, segs, rim)
    pt.revolve([(Rr - 0.045, 0.30), (Rr - 0.075, 0.12), (Rr - 0.085, -0.2)], c, segs, rim)
    pt.revolve([(Rr - 0.085, -0.2), (0, -0.2)], c, segs, "hub")

    def spoke(a0, a1, r0, r1, w0, w1, x0, x1, th):
        d0, d1 = (np.array([0, math.cos(a), math.sin(a)]) for a in (a0, a1))
        t0, t1 = np.cross(X, d0), np.cross(X, d1)
        rings = []
        for d, t, r, w, x in ((d0, t0, r0, w0, x0), (d1, t1, r1, w1, x1)):
            p = d * r + X * x
            rings.append([p - t * w * 0.5 - X * th, p - t * w * 0.5 - X * 0.02, p - t * w * 0.28, p + t * w * 0.28, p + t * w * 0.5 - X * 0.02, p + t * w * 0.5 - X * th])
        pt.loft(rings, rim, 30)
    P2 = 2 * math.pi
    if design == "Wheel_Vane":
        for k in range(5):
            a = P2 * k / 5
            for sg in (-1, 1):
                spoke(a + sg * 0.20, a + sg * 0.13, 0.12, Rr - 0.04, 0.085, 0.10, 0.25, 0.28, 0.09)
            pt.cyl(np.array([0.2, 0.13 * math.cos(a), 0.13 * math.sin(a)]), np.array([0.292, 0.13 * math.cos(a), 0.13 * math.sin(a)]), 0.02, 6, "chrome", cap_b="chrome")
    elif design == "Wheel_Turbine":
        for k in range(9):
            a = P2 * k / 9
            spoke(a, a + 0.34, 0.12, Rr - 0.04, 0.07, 0.115, 0.27, 0.285, 0.08)
    else:
        for k in range(8):
            a = P2 * k / 8
            for sg in (-1, 1):
                spoke(a, a + sg * 0.30, 0.16, Rr - 0.04, 0.05, 0.042, 0.24, 0.275, 0.07)
    pt.revolve([(0.20, 0.16), (0.20, 0.262), (0.17, 0.28), (0.085, 0.285), (0.08, 0.30), (0, 0.305)], c, 14, rim)
    return pt


MAT["rim_dark"] = ((0.11, 0.115, 0.125), 1, 0.8, 0.35, None)
MAT["rim_gold"] = ((0.42, 0.33, 0.17), 1, 0.85, 0.35, None)


def fit_wheels_a(car, design, prefix="_w_", lod=0):
    g = car.g
    obs, me, dm = [], None, None
    for sx in (1, -1):
        for z in (g.wz, -g.wzr):
            for kind in (("wheel", "disc") if lod == 0 else ("wheel",)):
                have = me if kind == "wheel" else dm
                if have is None:
                    ob = make_object(prefix + kind, wheel_a(design, lod) if kind == "wheel" else disc_part())
                    if kind == "wheel":
                        me = ob.data
                    else:
                        dm = ob.data
                else:
                    ob = bpy.data.objects.new(prefix + kind, have)
                    bpy.context.scene.collection.objects.link(ob)
                ob.location = to_bl((sx * (g.hw - 0.14), g.wr, z))
                ob.scale = (sx * g.wr, g.wr, g.wr)
                obs.append(ob)
    return obs