# The things the story is about: everything the player picks up, carries, loads or is told of, as one file of small
# models that share one painted atlas (items_tex.py) and so one material. Own designs, true sizes, metres.
#   blender-launcher.exe --background --python tools/blender/items_build.py -- <out folder> [<preview folder>] [only,these]
# writes items.glb (node "<name>" near, "<name>_far" far; origin on the ground under the middle, the longest side along X,
# the front towards +Z in Godot; "<name>_held": origin in the grip), items_col.jpg, items_nrm.jpg, items_orm.jpg.
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix, noise as mn
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import items_tex as tex

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, "..", "..", "assets", "models", "items")
PREVIEW = ARGS[1] if len(ARGS) > 1 and ARGS[1] != "-" else ""
ONLY = ARGS[2].split(",") if len(ARGS) > 2 else []
random.seed(9)

# atlas regions: cell, x0, y0, x1, y1 (y down)
CANVAS = (0, 0, 0, 1, 1)
OLIVE = (1, 0, 0, 1, 1)
WEB = (2, 0, 0.01, 1, 0.24)
ZIP = (2, 0, 0.51, 1, 0.74)
FELT = (2, 0, 0.76, 1, 1)
BOOK = (3, 0, 0, 0.67, 1)
LEATHER = (3, 0.69, 0, 1, 1)
SHOE = 4
DRILL = 5
KRAFT = (6, 0, 0, 0.74, 1)
LABEL = (6, 0.752, 0.003, 0.998, 0.497)
TAPE = (6, 0.76, 0.52, 1, 1)
BRASS = (8, 0, 0, 0.5, 0.5)
STEEL = (8, 0.5, 0, 1, 0.5)
ENAMEL = (8, 0, 0.5, 0.5, 1)
RUST = (8, 0.5, 0.5, 1, 1)
TIN = (9, 0.63, 0.0, 1, 0.62)
PAGES = (10, 0, 0.88, 1, 0.995)
OIL = (11, 0, 0, 1, 1)
SACK = (12, 0, 0, 1, 0.5)
EARTH = (12, 0, 0.5, 1, 1)
CLOTH = (13, 0, 0, 1, 1)
NOTE = (14, 0.004, 0.004, 0.496, 0.496)
MAP = (14, 0.504, 0.004, 0.996, 0.496)
SHEET = (14, 0.004, 0.504, 0.496, 0.996)
FACE = (14, 0.504, 0.504, 0.996, 0.996)
ORANGE = (15, 0, 0, 0.5, 0.5)
WHITE = (15, 0.5, 0, 1, 0.5)
RUBBER = (15, 0, 0.5, 0.5, 1)
RED = (15, 0.5, 0.5, 1, 1)


def board(k):
    return (7, 0, k / 8.0 + 0.004, 1, (k + 1) / 8.0 - 0.004)


def atlas(reg, u, v):
    """u, v 0..1 in the region (v down) -> texture coordinates."""
    c, x0, y0, x1, y1 = reg
    cy, cx = divmod(c, 4)
    e = 0.006
    u = min(max(u, 0.0), 1.0) * (1 - 2 * e) + e
    v = min(max(v, 0.0), 1.0) * (1 - 2 * e) + e
    return ((cx + x0 + (x1 - x0) * u) / 4.0, 1.0 - (cy + y0 + (y1 - y0) * v) / 4.0)


class Item:
    def __init__(self, name, ground=True):
        self.name = name
        self.ground = ground
        self.paper = 0                               # the first so many faces are a sheet: top, underside, top ...
        self.v = []
        self.f = []
        self.uv = []
        self.sm = []

    def add(self, verts, faces, uvs, smooth=True):
        b = len(self.v)
        self.v += [Vector(p) for p in verts]
        for f, u in zip(faces, uvs):
            self.f.append([b + i for i in f])
            self.uv.append(u)
            self.sm.append(smooth)

    def project(self, verts, faces, reg, k=1.6, smooth=True, turn=False, shift=(0, 0)):
        """Box projection: k cells a metre, less if the part would not fit its region."""
        verts = [Vector(p) for p in verts]
        lo = [min(p[i] for p in verts) for i in range(3)]
        ext = [max(p[i] for p in verts) - lo[i] for i in range(3)]
        rw = reg[3] - reg[1]
        rh = reg[4] - reg[2]
        out = []
        for f in faces:
            n = normal([verts[i] for i in f])
            ax = max(range(3), key=lambda i: abs(n[i]))
            a, b = ((1, 2), (0, 2), (0, 1))[ax]
            if turn:
                a, b = b, a
            s = min(k, 0.999 * rw / max(ext[a], 1e-6), 0.999 * rh / max(ext[b], 1e-6))
            fx = min(shift[0], max(0.0, 1 - ext[a] * s / rw))
            fy = min(shift[1], max(0.0, 1 - ext[b] * s / rh))
            out.append([atlas(reg, fx + (verts[i][a] - lo[a]) * s / rw, fy + 1 * (ext[b] - verts[i][b] + lo[b]) * s / rh) for i in f])
        self.add(verts, faces, out, smooth)


def normal(p):
    n = Vector((0, 0, 0))
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    return n.normalized() if n.length > 1e-12 else Vector((0, 0, 1))


def xf(verts, m):
    return [m @ Vector(p) for p in verts]


def at(x, y, z, rx=0.0, ry=0.0, rz=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")


def rbox(sx, sy, sz, bev=0.0, seg=1):
    """A box about the origin with rounded edges."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    if bev > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=bev, segments=seg, profile=0.6, affect="EDGES")
    bm.verts.index_update()
    v = [p.co.copy() for p in bm.verts]
    f = [[q.index for q in g.verts] for g in bm.faces]
    bm.free()
    return v, f


def box(it, size, m, reg, bev=0.002, k=1.6, seg=1, smooth=False, turn=False, shift=(0, 0)):
    v, f = rbox(*size, bev, seg)
    lt = Item("t")
    lt.project(v, f, reg, k, smooth, turn, shift)
    it.add(xf(lt.v, m), lt.f, lt.uv, smooth)


def tube(it, path, r, reg, seg=8, closed=False, k=1.6, flat=1.0, caps=True):
    """A round cord along path (r may be a list)."""
    path = [Vector(p) for p in path]
    n = len(path)
    vs = []
    up = None
    ln = [0.0]
    for i in range(1, n + (1 if closed else 0)):
        ln.append(ln[-1] + (path[i % n] - path[i - 1]).length)
    for i in range(n):
        a = path[(i - 1) % n] if closed or i > 0 else path[i]
        b = path[(i + 1) % n] if closed or i < n - 1 else path[i]
        t = (b - a).normalized()
        if up is None:
            up = t.orthogonal().normalized()
        up = (up - t * up.dot(t)).normalized()
        sd = t.cross(up)
        ri = r[i] if isinstance(r, (list, tuple)) else r
        for j in range(seg):
            q = 2 * math.pi * j / seg
            vs.append(path[i] + up * math.cos(q) * ri + sd * math.sin(q) * ri * flat)
    fs, us = [], []
    rw = reg[3] - reg[1]
    rh = reg[4] - reg[2]
    top = max(ln[-1], 1e-6)
    s = min(k, rw / top) / rw
    for i in range(n if closed else n - 1):
        for j in range(seg):
            i2 = (i + 1) % n
            j2 = (j + 1) % seg
            fs.append([i * seg + j, i2 * seg + j, i2 * seg + j2, i * seg + j2])
            v0 = min(j / seg * 0.12 / rh, 1.0)
            v1 = min((j + 1) / seg * 0.12 / rh, 1.0)
            us.append([atlas(reg, ln[i] * s, v0), atlas(reg, ln[i + 1] * s, v0), atlas(reg, ln[i + 1] * s, v1), atlas(reg, ln[i] * s, v1)])
    if caps and not closed:
        for i, o in ((0, 1), (n - 1, -1)):
            fs.append([i * seg + j for j in range(seg)][::o])
            us.append([atlas(reg, 0.5 + 0.04 * math.cos(6.28 * j / seg), 0.5 + 0.04 * math.sin(6.28 * j / seg)) for j in range(seg)])
    it.add(vs, fs, us, True)


def ribbon(it, path, side, up, w, th, reg, k=1.6, closed=False):
    """Flat webbing with a thickness: path points, the direction of its width and of its outside at each."""
    n = len(path)
    vs = []
    ln = [0.0]
    for i in range(n):
        p = Vector(path[i])
        s = Vector(side[i] if isinstance(side, list) else side).normalized()
        u = Vector(up[i]).normalized()
        if i:
            ln.append(ln[-1] + (p - Vector(path[i - 1])).length)
        for a, b in ((-1, 0), (-1, 1), (1, 1), (1, 0)):
            vs.append(p + s * a * w / 2 + u * b * th)
    rw = reg[3] - reg[1]
    s = min(k / rw, 1.0 / max(ln[-1], 1e-6))
    fs, us = [], []
    rows = ((0.0, 0.03), (0.0, 1.0), (0.97, 1.0), (0.0, 1.0))
    for i in range(n - 1):
        for j in range(4):
            j2 = (j + 1) % 4
            a, b = rows[j]
            fs.append([i * 4 + j, i * 4 + j2, i * 4 + 4 + j2, i * 4 + 4 + j])
            us.append([atlas(reg, ln[i] * s, a), atlas(reg, ln[i] * s, b), atlas(reg, ln[i + 1] * s, b), atlas(reg, ln[i + 1] * s, a)])
    for i in (0, n - 1):
        fs.append([i * 4 + j for j in range(4)])
        us.append([atlas(reg, 0.01, 0.01)] * 4)
    it.add(vs, fs, us, True)


def lathe(it, prof, reg, seg=24, m=None, k=1.6, smooth=True, bump=None):
    """Turned about Z: prof = [(r, z)], from the bottom up; r 0 closes it."""
    vs, fs, us = [], [], []
    ln = [0.0]
    for i in range(1, len(prof)):
        ln.append(ln[-1] + math.hypot(prof[i][0] - prof[i - 1][0], prof[i][1] - prof[i - 1][1]))
    rm = max(p[0] for p in prof)
    rw = reg[3] - reg[1]
    rh = reg[4] - reg[2]
    su = min(k * 2 * math.pi * rm / rw, 1.0)
    sv = min(k / rh, 1.0 / max(ln[-1], 1e-6))
    for i, (r, z) in enumerate(prof):
        for j in range(seg):
            q = 2 * math.pi * j / seg
            p = Vector((r * math.cos(q), r * math.sin(q), z))
            if bump and r > 0:
                p = bump(p, q)
            vs.append(p)
    for i in range(len(prof) - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            q = [i * seg + j, i * seg + j2, (i + 1) * seg + j2, (i + 1) * seg + j]
            u = [atlas(reg, j / seg * su, 1 - ln[i] * sv), atlas(reg, (j + 1) / seg * su, 1 - ln[i] * sv),
                 atlas(reg, (j + 1) / seg * su, 1 - ln[i + 1] * sv), atlas(reg, j / seg * su, 1 - ln[i + 1] * sv)]
            if prof[i][0] == 0:
                q, u = [q[0], q[2], q[3]], [u[0], u[2], u[3]]
            elif prof[i + 1][0] == 0:
                q, u = [q[0], q[1], q[3]], [u[0], u[1], u[3]]
            fs.append(q)
            us.append(u)
    it.add(xf(vs, m) if m else vs, fs, us, smooth)


def curve(pts, n):
    """Points on a smooth line through pts (Catmull-Rom)."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    m = len(p) - 3
    for i in range(n):
        t = i / (n - 1) * m
        k = min(int(t), m - 1)
        t -= k
        a, b, c, d = p[k:k + 4]
        out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def ridge(p, seed):
    n = mn.noise(p + Vector((seed, seed * 1.7, -seed)))
    return 1.0 - min(abs(n) * 3.2, 1.0)


def soft_box(it, size, regs, div=(8, 6, 6), crush=0.003, wave=0.002, seed=1, m=None, round_=0.004, k=1.6, smooth=True, shape=None):
    """A box with dents and tired corners. regs: a region, or {"side", "end", "top", "bottom"} with prints that fill the face."""
    sx, sy, sz = size
    nx, ny, nz = div
    index, vs = {}, []

    def vert(i, j, l):
        key = (i, j, l)
        if key not in index:
            p = Vector((i / nx - 0.5, j / ny - 0.5, l / nz))
            q = Vector((p.x * sx, p.y * sy, p.z * sz))
            on = [i in (0, nx), j in (0, ny), l in (0, nz)]
            c = Vector((0, 0, sz / 2))
            if sum(on) >= 2:           # an edge, a corner
                pull = round_ * (1 if sum(on) == 2 else 1.5)
                cr = max(0.0, mn.noise(q * 9 + Vector((seed, 0, 0)))) * crush * (5 if sum(on) == 3 else 2.5)
                for ax in range(3):
                    if on[ax]:
                        q[ax] += (pull + cr) * (1 if q[ax] < c[ax] else -1) * (0.0 if ax == 2 and l == 0 else 1.0)
            else:
                ax = on.index(True)
                if not (ax == 2 and l == 0):
                    q[ax] += (mn.noise(q * 7 + Vector((0, seed, 0))) * wave) * 2
            if shape:
                q = shape(q, p)
            index[key] = len(vs)
            vs.append(q)
        return index[key]
    fs, us = [], []

    def face(kind, a, b, c, d, u0, v0, u1, v1, ex, ey):
        fs.append([a, b, c, d])
        if isinstance(regs, dict):
            reg = regs[kind]
        else:
            reg = regs
            s = min(k, 1.0 / max(ex / (reg[3] - reg[1]), ey / (reg[4] - reg[2]), 1e-6))
            fu = ex * s / (reg[3] - reg[1])
            fv = ey * s / (reg[4] - reg[2])
            u0, u1, v0, v1 = u0 * fu, u1 * fu, v0 * fv, v1 * fv
        us.append([atlas(reg, u0, v1), atlas(reg, u1, v1), atlas(reg, u1, v0), atlas(reg, u0, v0)])
    for i in range(nx):
        for l in range(nz):
            u0, u1, v0, v1 = i / nx, (i + 1) / nx, 1 - (l + 1) / nz, 1 - l / nz
            face("side", vert(i, 0, l), vert(i + 1, 0, l), vert(i + 1, 0, l + 1), vert(i, 0, l + 1), u0, v0, u1, v1, sx, sz)
            face("side", vert(nx - i, ny, l), vert(nx - i - 1, ny, l), vert(nx - i - 1, ny, l + 1), vert(nx - i, ny, l + 1), u0, v0, u1, v1, sx, sz)
    for j in range(ny):
        for l in range(nz):
            u0, u1, v0, v1 = j / ny, (j + 1) / ny, 1 - (l + 1) / nz, 1 - l / nz
            face("end", vert(nx, j, l), vert(nx, j + 1, l), vert(nx, j + 1, l + 1), vert(nx, j, l + 1), u0, v0, u1, v1, sy, sz)
            face("end", vert(0, ny - j, l), vert(0, ny - j - 1, l), vert(0, ny - j - 1, l + 1), vert(0, ny - j, l + 1), u0, v0, u1, v1, sy, sz)
    for i in range(nx):
        for j in range(ny):
            u0, u1, v0, v1 = i / nx, (i + 1) / nx, 1 - (j + 1) / ny, 1 - j / ny
            face("top", vert(i, j, nz), vert(i + 1, j, nz), vert(i + 1, j + 1, nz), vert(i, j + 1, nz), u0, v0, u1, v1, sx, sy)
            face("bottom", vert(i, j + 1, 0), vert(i + 1, j + 1, 0), vert(i + 1, j, 0), vert(i, j, 0), u0, v0, u1, v1, sx, sy)
    it.add(xf(vs, m) if m else vs, fs, us, smooth)


def cartons(cell):
    return {"side": (cell, 0, 0, 1, 0.373), "end": (cell, 0, 0.378, 0.5, 0.748), "top": (cell, 0, 0.754, 1, 1), "bottom": (cell, 0.5, 0.378, 1, 0.748)}


# =============================================================================================== the holdall

STRAP_X = 0.135


def bag_point(t, a, held, pit):
    """The bag's canvas: t -1..1 from end to end, a: angle from the top (rad), y towards +y for 0 < a < pi."""
    L = 0.292
    s, c = math.sin(a), math.cos(a)
    end = abs(t)
    mid = 1 - t * t
    if held:
        hh = 0.137 - 0.006 * end
        w = 0.128 + 0.012 * mid
        nb = 2.7
    else:
        hh = 0.139 - 0.034 * mid + 0.008 * math.sin(4.2 * t + 0.8) * mid
        if c < 0:
            hh = 0.139                               # the top sags, the bottom lies flat
        w = 0.139 + 0.021 * mid
        nb = 5.0
    n = nb if c < 0 else 2.35
    y = w * math.copysign(abs(s) ** (2 / n), s)
    z = hh * math.copysign(abs(c) ** (2 / n), c)
    if c < 0 and not held:
        y *= 1 + 0.05 * mid * abs(s)                 # the sides belly out just above the ground
    x = L * t
    if end > 0.88:
        q = (end - 0.88) / 0.12
        e = 1 - 0.075 * q * q
        y *= e
        z = z * e if held or c > 0 else z
    p = Vector((x, y, z))
    out = Vector((0, s, c)).normalized()
    f = Vector((x * 7, y * 5, z * 9))
    amp = 0.0085 if held else 0.0125
    low = 1.0 if c > -0.75 or held else 0.12         # flat where it stands
    fold = ridge(f + Vector((z * 6, 0, x * 3)), 3.0) ** 2 * smooth01(-0.3, 0.6, mn.noise(f * 0.6 + Vector((9, 1, 2))) + 0.25)
    d = (amp * fold + 0.009 * mn.noise(f * 0.55 + Vector((4, 4, 0)))) * low
    pinch = math.exp(-((abs(x) - STRAP_X) / 0.02) ** 2)
    d -= 0.004 * pinch * low
    d += 0.0035 * math.exp(-(1 - end) / 0.05) * math.sin(a * 17 + 2 * math.sin(a * 3)) * low * smooth01(0.0, 0.05, 1 - end)
    if held:
        p.z += 0.016 * pinch * max(c, 0) ** 2 - 0.02 * end ** 3
        d += 0.004 * pinch * max(c, 0) * math.sin(a * 11)
    elif c > 0:
        p.z -= 0.022 * max(c, 0) ** 2 * smooth01(0.0, 0.7, mn.noise(Vector((x * 5, y * 3, 7.7))) + 0.3) * mid
    if pit:
        # the zip stands open: a dip with the notes in it
        o = 1 - ((x - 0.02) / 0.15) ** 2
        if o > 0 and c > 0:
            half = 0.058 * math.sqrt(o)
            if abs(y) < half + 0.02:
                p.z -= 0.05 * (1 - smooth01(half - 0.012, half + 0.012, abs(y)))
    return p + out * d


def smooth01(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def holdall(name, reg, held=False, notes=False):
    it = Item(name, not held)
    NT, NA = 34, 44
    lift = min(bag_point(t / 10.0 - 1, math.pi, held, False).z for t in range(21))
    base = -lift

    def P(t, a):
        p = bag_point(t, a, held, notes)
        p.z += base
        if not held:
            p.z = max(p.z, 0.002)
        return p
    vs, fs, us = [], [], []
    k = 1.62
    for i in range(NT + 1):
        # rings closer together at the two ends
        t = -math.cos(math.pi * i / NT) * 0.35 + (2 * i / NT - 1) * 0.65
        for j in range(NA + 1):
            vs.append((t, 2 * math.pi * j / NA))
    pos = [P(*q) for q in vs]
    arc = {}
    for i in range(NT + 1):
        ln = [0.0]
        for j in range(NA):
            ln.append(ln[-1] + (pos[i * (NA + 1) + j + 1] - pos[i * (NA + 1) + j]).length)
        for j in range(NA + 1):
            arc[i, j] = min(ln[j], ln[-1] - ln[j])
    for i in range(NT):
        for j in range(NA):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            fs.append([a * (NA + 1) + b for a, b in q])
            us.append([atlas(reg, (pos[a * (NA + 1) + b].x + 0.305) * k, arc[a, b] * k + 0.02) for a, b in q])
    it.add(pos, fs, us)
    # the ends: a panel with piping round it and a flat pocket on it
    for sg in (-1, 1):
        ring = [P(sg, 2 * math.pi * j / NA) for j in range(NA)]
        c = sum(ring, Vector()) / NA
        ev, ef, eu = [], [], []
        sc = [1.0, 0.86, 0.6, 0.3]
        for s in sc:
            for p in ring:
                q = c + (p - c) * s
                q.x = c.x + sg * 0.014 * (1 - s * s) + sg * 0.004 * mn.noise(Vector((q.y * 14, q.z * 14, sg)))
                ev.append(q)
        ev.append(c + Vector((sg * 0.014, 0, 0)))
        uv = lambda p: atlas(reg, 0.5 + (p.y) * k, 0.62 - (p.z - 0.14) * k)
        for r in range(3):
            for j in range(NA):
                f = [r * NA + j, r * NA + (j + 1) % NA, (r + 1) * NA + (j + 1) % NA, (r + 1) * NA + j]
                ef.append(f)
                eu.append([uv(ev[x]) for x in f])
        for j in range(NA):
            f = [3 * NA + j, 3 * NA + (j + 1) % NA, 4 * NA]
            ef.append(f)
            eu.append([uv(ev[x]) for x in f])
        it.add(ev, ef, eu)
        tube(it, [p + Vector((sg * 0.001, 0, 0)) for p in ring[::2]], 0.0042, WEB, 6, True)
        # pocket: a flat pad with its zip across the top
        pv, pf, pu = [], [], []
        n = 12
        pw, ph = 0.088, 0.062
        cz = c.z - 0.012
        for a in range(n + 1):
            for b in range(n + 1):
                u, v = a / n * 2 - 1, b / n * 2 - 1
                x = u * pw * (1 - 0.06 * v * v)
                z = v * ph
                th = 0.02 * (1 - abs(u) ** 6) ** 0.5 * (1 - abs(v) ** 6) ** 0.5
                th += 0.004 * mn.noise(Vector((x * 22, z * 22, 3 * sg)))* (1 - max(abs(u), abs(v)) ** 4)
                pv.append(Vector((c.x + sg * (0.008 + th), x, cz + z)))
        for a in range(n):
            for b in range(n):
                f = [a * (n + 1) + b, (a + 1) * (n + 1) + b, (a + 1) * (n + 1) + b + 1, a * (n + 1) + b + 1]
                pf.append(f)
                pu.append([atlas(reg, 0.3 + pv[i].y * k * 1.1, 0.3 - (pv[i].z - 0.14) * k * 1.1) for i in f])
        it.add(pv, pf, pu)
        zp = []
        for i in range(9):
            y = -0.07 + 0.14 * i / 8
            zp.append(Vector((c.x + sg * 0.0275 * (1 - 0.18 * abs(y / 0.07) ** 4), y, cz + 0.034)))
        ribbon(it, zp, (0, 0, 1), [(sg, 0, 0)] * 9, 0.02, 0.0025, ZIP)
        box(it, (0.006, 0.008, 0.013), at(c.x + sg * 0.031, 0.056, cz + 0.032), STEEL, 0.001)
        box(it, (0.003, 0.006, 0.024), at(c.x + sg * 0.034, 0.056, cz + 0.016, 0.12), WEB, 0.001)
        # the ring the shoulder strap hangs on
        rz = c.z + 0.088
        rx = c.x + sg * 0.012
        ribbon(it, [Vector((c.x + sg * 0.004, 0, rz + 0.026)), Vector((rx, 0, rz + 0.012)), Vector((rx + sg * 0.002, 0, rz))], (0, 1, 0), [(sg, 0, 0)] * 3, 0.034, 0.003, WEB)
        rr = [Vector((rx + sg * 0.004, 0.017 * math.cos(q), rz - 0.004 + 0.013 * math.sin(q))) for q in [2 * math.pi * i / 12 for i in range(12)]]
        tube(it, rr, 0.0022, STEEL, 5, True)
    # the zip along the top
    if not notes:
        zp = [P(-0.93 + 1.86 * i / 22, 0.0) + Vector((0, 0, 0.0008)) for i in range(23)]
        ribbon(it, zp, (0, 1, 0), [(0, 0, 1)] * 23, 0.034, 0.0028, ZIP)
        s = P(-0.83, 0.0)
        box(it, (0.017, 0.011, 0.008), at(s.x, s.y, s.z + 0.006), STEEL, 0.0015)
        box(it, (0.036, 0.008, 0.003), at(s.x + 0.02, s.y + 0.006, s.z + 0.009, 0, 0.05, 0.35), LEATHER, 0.001)
    else:
        for sy in (-1, 1):
            zp = []
            for i in range(27):
                x = -0.27 + 0.54 * i / 26
                o = max(0.0, 1 - ((x - 0.02) / 0.15) ** 2)
                y = sy * (0.004 + 0.062 * math.sqrt(o))
                a = math.atan2(y, 0.12)
                q = P(x / 0.292, a)
                for _ in range(4):
                    a += (y - q.y) / 0.13
                    q = P(x / 0.292, a)
                zp.append(q + Vector((0, 0, 0.004 if o > 0 else 0.0008)))
            ribbon(it, zp, (0, 1, 0.0), [(0, 0, 1)] * 27, 0.017, 0.0032, ZIP)
        r = random.Random(4)
        top = P(0.05, 0.62).z
        for i in range(11):
            x = 0.02 + r.uniform(-0.07, 0.07)
            y = r.uniform(-0.014, 0.014) * (1 - ((x - 0.02) / 0.13) ** 2)
            bundle(it, at(x, y, top - 0.026 + 0.0022 * i, r.uniform(-0.2, 0.2), r.uniform(-0.2, 0.2), r.uniform(-0.45, 0.45) + 3.14 * (i % 3 == 0)), i % 2, r, 0.112, 0.058)
    # webbing round the bag at two places, and the handles that grow out of it
    a0 = 0.86
    for sx in (-1, 1):
        t = sx * STRAP_X / 0.292
        path, up = [], []
        for i in range(29):
            a = a0 + (2 * math.pi - 2 * a0) * i / 28
            p = P(t, a)
            path.append(p + Vector((0, math.sin(a), math.cos(a))) * (0.0032 if held else 0.005 if math.cos(a) > -0.8 else 0.0005))
            up.append((0, math.sin(a), math.cos(a) if held or math.cos(a) > -0.5 else 0.2))
        ribbon(it, path, (1, 0, 0), up, 0.036, 0.0032, WEB)
        for sy in (a0 + 0.12, -a0 - 0.12):              # the stitched box
            p = P(t, sy)
            n = Vector((0, math.sin(sy), math.cos(sy))).normalized()
            q = P(t, sy + 0.3 * (1 if sy > 0 else -1))
            ribbon(it, [p + n * 0.0062, (p + q) / 2 + n * 0.0078, q + n * 0.0062], (1, 0, 0), [n, n, n], 0.033, 0.0016, LEATHER)
    top = P(0.0, 0.0).z
    if held:
        g = top + 0.118                                    # the grip
        for sy in (-1, 1):
            A = P(-STRAP_X / 0.292, sy * a0)
            B = P(STRAP_X / 0.292, sy * a0)
            pts = curve([A, A.lerp(Vector((-0.052, 0.010 * sy, g - 0.006)), 0.55) + Vector((0, 0.004 * sy, 0.004)), Vector((-0.052, 0.010 * sy, g - 0.006)),
                         Vector((0, 0.006 * sy, g)), Vector((0.052, 0.010 * sy, g - 0.006)), B.lerp(Vector((0.052, 0.010 * sy, g - 0.006)), 0.55) + Vector((0, 0.004 * sy, 0.004)), B], 21)
            sd = []
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, 20)] - pts[max(i - 1, 0)]).normalized()
                sd.append(d.cross(Vector((0, sy, 0.25))).normalized())
            ribbon(it, pts, sd, [(0, sy, 0.1)] * 21, 0.034, 0.0032, WEB)
        tube(it, [Vector((x, 0, g + 0.002 - 14 * x * x * 0.3)) for x in (-0.05, -0.048, -0.024, 0, 0.024, 0.048, 0.05)], [0.012, 0.0165, 0.0165, 0.0165, 0.0165, 0.0165, 0.012], LEATHER, 10)
        it.v = [p - Vector((0, 0, g)) for p in it.v]
    else:
        for sy in (-1, 1):
            A = P(-STRAP_X / 0.292, sy * a0)
            B = P(STRAP_X / 0.292, sy * a0)
            fl = 0.028 if sy > 0 else 0.0
            side = lambda x, a, o: P(x / 0.292, sy * a) + Vector((0, sy * math.sin(a), math.cos(a))) * o
            pts = curve([A, side(-0.137, 0.62, 0.012), side(-0.105, 0.62, 0.047 - fl * 0.5), side(-0.045, 1.0, 0.034), side(0.01, 1.16 + fl * 4, 0.018),
                         side(0.06, 1.0, 0.03), side(0.11, 0.66, 0.045), side(0.138, 0.62, 0.012), B], 27)
            sd, up = [], []
            c0 = Vector((0, 0, base))
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, 26)] - pts[max(i - 1, 0)]).normalized()
                o = (p - Vector((p.x, 0, base))).normalized()
                o = (o - d * o.dot(d)).normalized()
                sd.append(d.cross(o))
                up.append(o)
            ribbon(it, pts, sd, up, 0.032, 0.0032, WEB)
        # the shoulder strap thrown over the back
        pts = []
        for i in range(25):
            t = -0.94 + 1.88 * i / 24
            a = 0.35 + 0.95 * math.sin(math.pi * i / 24) ** 0.7 + 0.1 * math.sin(i * 0.9)
            pts.append(P(t, a) + Vector((0, math.sin(a), math.cos(a))) * (0.0075 + 0.006 * abs(math.sin(i * 0.8))))
        c = 0.0
        e = [Vector((-0.311, 0.004, base + 0.082)), Vector((0.311, 0.004, base + 0.082))]
        pts = curve([e[0], e[0] + Vector((-0.004, 0.012, 0.03))] + pts[1:-1:2] + [e[1] + Vector((0.004, 0.012, 0.03)), e[1]], 40)
        sd, up = [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, 39)] - pts[max(i - 1, 0)]).normalized()
            o = (p - Vector((p.x * 0.93, 0, base))).normalized()
            o = (o - d * o.dot(d)).normalized()
            sd.append(d.cross(o))
            up.append(o)
        ribbon(it, pts, sd, up, 0.036, 0.003, WEB)
    return it


# =============================================================================================== money, paper, books

def bundle(it, m, kind=0, r=None, w=0.146, d=0.072, h=0.013):
    """A banded bundle of notes."""
    y0 = kind * 0.4375
    top = (10, 0.004, y0 + 0.004, 0.996, y0 + 0.43)
    v, f = rbox(w, d, h)
    us = []
    for g in f:
        n = normal([v[i] for i in g])
        if abs(n.z) > 0.5:
            us.append([atlas(top, v[i].x / w + 0.5, 0.5 - v[i].y / d) for i in g])
        else:
            ax = 1 if abs(n.x) > 0.5 else 0
            us.append([atlas(PAGES, v[i][ax] * 6 + 0.5, 0.5 - v[i].z / h) for i in g])
    it.add(xf(v, m), f, us, False)
    v, f = rbox(0.03, d + 0.0012, h + 0.0012)
    lt = Item("t")
    lt.project(v, f, (6, 0.80, 0.02, 0.99, 0.10) if kind == 0 else (15, 0.55, 0.55, 0.95, 0.95), 1.6, False)
    it.add(xf(v, m), f, lt.uv, False)


def cash():
    it = Item("cash")
    r = random.Random(12)
    n = 0
    for layer, (nx, ny) in enumerate(((3, 3), (3, 3), (3, 3), (2, 3), (2, 2), (1, 2), (1, 1))):
        for i in range(nx):
            for j in range(ny):
                x = (i - (nx - 1) / 2) * 0.152 + r.uniform(-0.006, 0.006) + (0.02 if layer > 2 else 0)
                y = (j - (ny - 1) / 2) * 0.078 + r.uniform(-0.004, 0.004)
                bundle(it, at(x, y, 0.0068 + layer * 0.0135, 0, 0, r.uniform(-0.05, 0.05) * (1 + layer * 1.2)), (i + j + layer) % 2, r)
                n += 1
    bundle(it, at(0.02, -0.158, 0.007, 0, 0, 0.5), 1, r)
    bundle(it, at(0.245, 0.09, 0.02, 0, 0.28, 1.2), 0, r)
    return it


def ledger():
    it = Item("ledger")
    w, d = 0.31, 0.215                       # lying on its back board, the spine along the back
    for z, tilt in ((0.0022, 0.0), (0.0412, 0.016)):
        v, f = rbox(w, d, 0.0044, 0.0012)
        us = [[atlas(BOOK, v[i].x / w + 0.5, 0.5 - v[i].y / d) for i in g] for g in f]
        it.add(xf(v, at(0, 0, z, tilt)), f, us, False)
    # the pages, swollen a little at the open edge
    v, f = rbox(w - 0.012, d - 0.01, 0.0345)
    us = []
    for p in v:
        if p.y < 0 and p.z > 0:
            p.z -= 0.0016
    for g in f:
        n = normal([v[i] for i in g])
        ax = 1 if abs(n.x) > 0.5 else 0
        us.append([atlas(PAGES, v[i][ax] * 3 + 0.5, 0.5 - v[i].z / 0.036) for i in g])
    it.add(xf(v, at(0, 0.002, 0.0216)), f, us, False)
    # rounded leather spine with bands
    sp = [(math.cos(q) * 0.011 + d / 2 - 0.002, math.sin(q) * 0.0225 + 0.0218) for q in [math.pi * (i / 8 - 0.5) for i in range(9)]]
    vs, fs, us = [], [], []
    for x in (-w / 2, w / 2):
        vs += [Vector((x, y, z)) for y, z in sp]
    for i in range(8):
        fs.append([i, i + 1, i + 10, i + 9])
        us.append([atlas(LEATHER, i / 8, 0), atlas(LEATHER, (i + 1) / 8, 0), atlas(LEATHER, (i + 1) / 8, 1), atlas(LEATHER, i / 8, 1)])
    for o in (0, 9):
        fs.append([o + i for i in range(9)])
        us.append([atlas(LEATHER, 0.5, 0.5)] * 9)
    it.add(vs, fs, us)
    for x in (-0.11, -0.04, 0.04, 0.11):
        tube(it, [Vector((x, y + 0.0004, z)) for y, z in sp], 0.0026, LEATHER, 5)
    for sx in (-1, 1):                       # leather corners
        for z in (0.0022, 0.0412):
            m = at(sx * w / 2, -d / 2, z - (0.0017 if z > 0.01 else 0), 0.016 if z > 0.01 else 0) @ Matrix.Rotation(sx * math.pi / 4, 4, "Z")
            v, f = rbox(0.046, 0.046, 0.0052)
            v = [m @ p for p in v]
            v = [Vector((max(-w / 2 - 0.0006, min(w / 2 + 0.0006, p.x)), max(-d / 2 - 0.0006, p.y), p.z)) for p in v]
            lt = Item("t")
            lt.project(v, f, LEATHER, 3.0, False)
            it.add(v, f, lt.uv, False)
    ribbon(it, curve([(0.05, 0.05, 0.0385), (0.052, -0.09, 0.038), (0.056, -0.112, 0.034), (0.06, -0.122, 0.012), (0.066, -0.14, 0.002)], 9), (1, 0, 0), [(0, 0, 1), (0, 0, 1), (0, -1, 1), (0, -1, 0.4), (0, -1, 0.2), (0, -1, 0.1), (0, -1, 0.3), (0, 0, 1), (0, 0, 1)], 0.008, 0.0008, RED)
    return it


def sheet(name, reg, w=0.15, d=0.15, curl=0.006, seed=1):
    """A sheet of paper that has been folded in four."""
    it = Item(name)
    n = 10
    vs = []
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n - 0.5, j / n - 0.5
            z = 0.001 + curl * (abs(u) * 1.3 + abs(v) * 0.9) + 0.0015 * mn.noise(Vector((u * 5, v * 5, seed))) + curl * 1.6 * max(0, u * v) * 2
            vs.append(Vector((u * w, v * d, max(z, 0.0008))))
    nv = len(vs)
    vs += [p - Vector((0, 0, 0.0006)) for p in vs]
    fs, us = [], []
    for i in range(n):
        for j in range(n):
            f = [i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1]
            uv = [atlas(reg, i / n, 1 - j / n), atlas(reg, (i + 1) / n, 1 - j / n), atlas(reg, (i + 1) / n, 1 - (j + 1) / n), atlas(reg, i / n, 1 - (j + 1) / n)]
            fs += [f, [x + nv for x in f][::-1]]
            us += [uv, [atlas(KRAFT, 0.1, 0.1)] * 4]
    it.add(vs, fs, us)
    it.paper = len(fs)
    return it


def watch_parts(it, m):
    t = Item("t")
    lathe(t, [(0, 0.0), (0.016, 0.0008), (0.0225, 0.0035), (0.0245, 0.0065), (0.0235, 0.0095), (0.0215, 0.0108), (0.0205, 0.0102)], BRASS, 28, k=4)
    n = 28                                    # the face
    vs = [Vector((0, 0, 0.0106))] + [Vector((0.0208 * math.cos(2 * math.pi * i / n), 0.0208 * math.sin(2 * math.pi * i / n), 0.0102)) for i in range(n)]
    fs = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    us = [[atlas(FACE, 0.5 + vs[i].x / 0.0446, 0.5 - vs[i].y / 0.0446) for i in f] for f in fs]
    t.add(vs, fs, us)
    tube(t, [(0, 0.0235, 0.0065), (0, 0.0285, 0.0065)], 0.0022, BRASS, 8, k=4)
    lathe(t, [(0, 0), (0.0032, 0.0002), (0.0034, 0.0016), (0.0032, 0.0032), (0, 0.0036)], BRASS, 10, at(0, 0.0284, 0.0065, -math.pi / 2), k=4)
    tube(t, [Vector((0.0068 * math.cos(q), 0.034 + 0.0062 * math.sin(q), 0.0065)) for q in [2 * math.pi * i / 14 for i in range(14)]], 0.0011, BRASS, 5, True, k=4)
    it.add(xf(t.v, m), t.f, t.uv)


def watch():
    """The watch wrapped in the note: the note open under it."""
    it = sheet("watch", NOTE, 0.17, 0.17, 0.012, 3)
    it.name = "watch"
    watch_parts(it, at(0.004, -0.006, 0.0045, 0.03, -0.04, 0.35))
    ch = curve([(-0.010, 0.030, 0.012), (-0.03, 0.048, 0.007), (-0.055, 0.03, 0.0095), (-0.05, -0.002, 0.008), (-0.036, -0.032, 0.0065), (-0.05, -0.055, 0.011)], 34)
    for i in range(33):                       # links, every other one on edge
        a, b = ch[i], ch[i + 1]
        d = (b - a).normalized()
        o = Vector((0, 0, 1)) if i % 2 else d.cross(Vector((0, 0, 1))).normalized()
        c = (a + b) / 2
        tube(it, [c + d * 0.0034 * math.cos(q) + o * 0.0016 * math.sin(q) for q in [2 * math.pi * k / 6 for k in range(6)]], 0.0006, BRASS, 3, True, k=4)
    return it


def key():
    it = Item("key")
    z = 0.004
    tube(it, [(-0.03, 0, z), (0.036, 0, z)], 0.0027, BRASS, 8, k=4)
    tube(it, [Vector((-0.041 + 0.0115 * math.cos(q), 0.0095 * math.sin(q), z)) for q in [2 * math.pi * i / 14 for i in range(14)]], 0.0024, BRASS, 6, True, k=4)
    box(it, (0.011, 0.014, 0.003), at(0.028, -0.008, z), BRASS, 0.0004, 4)
    box(it, (0.003, 0.006, 0.0032), at(0.028, -0.0135, z), RUBBER, 0.0, 4)
    lathe(it, [(0, 0), (0.0155, 0), (0.0162, 0.0008), (0.0155, 0.0016), (0, 0.0016)], BRASS, 20, at(-0.082, 0.012, 0.001), k=4)
    tube(it, curve([(-0.052, 0.002, z), (-0.06, 0.012, 0.003), (-0.068, 0.012, 0.004), (-0.07, 0.006, 0.003), (-0.058, -0.002, 0.004), (-0.052, 0.002, z)], 14), 0.0008, SACK, 5)
    return it


# =============================================================================================== boxes

def carton(name, cell, size, seed):
    it = Item(name)
    w, d, h = size
    soft_box(it, size, cartons(cell), (9, 7, 6), 0.0014, 0.0016, seed)
    # the two flaps' slit and the tape over it stand proud of the top
    z = h
    pts = [Vector((-w / 2 + 0.0015, 0, h - 0.065)), Vector((-w / 2 + 0.0012, 0, h - 0.006))] + [Vector((x * (w / 2 - 0.005), 0, z - 0.0028 + 0.0008 * math.sin(x * 9 + seed))) for x in [-1 + 2 * i / 10 for i in range(11)]] + [Vector((w / 2 - 0.0012, 0, h - 0.006)), Vector((w / 2 - 0.0015, 0, h - 0.055))]
    up = [Vector((-1, 0, 0.2)), Vector((-1, 0, 0.4))] + [Vector((0, 0, 1))] * 11 + [Vector((1, 0, 0.4)), Vector((1, 0, 0.2))]
    ribbon(it, pts, (0, 1, 0), up, 0.05, 0.0042, TAPE)
    return it


def pallet():
    """Half a dozen boxes of drills on a small display pallet (0.6 x 0.4 m), strapped."""
    it = Item("pallet_drills")
    for i in range(5):
        box(it, (0.6, 0.068, 0.016), at(0, (i - 2) * 0.083, 0.102), board(i % 8), 0.002, 1.6)
    for x in (-0.255, 0, 0.255):
        box(it, (0.075, 0.4, 0.016), at(x, 0, 0.086), board(5), 0.002, 1.6, turn=True)
        for y in (-0.165, 0, 0.165):
            box(it, (0.075, 0.068, 0.062), at(x, y, 0.047), board(6), 0.002, 1.6)
        box(it, (0.075, 0.4, 0.016), at(x, 0, 0.008), board(7), 0.002, 1.6, turn=True)
    r = random.Random(8)
    for l in range(2):
        for i in range(2):
            m = at((i - 0.5) * 0.297, 0, 0.111 + l * 0.158, 0, 0, r.uniform(-0.012, 0.012) + (math.pi / 2)) if l == 0 else at(0, (i - 0.5) * 0.194, 0.111 + l * 0.158, 0, 0, r.uniform(-0.012, 0.012) + math.pi * i)
            soft_box(it, (0.384, 0.29, 0.156) if l == 0 else (0.586, 0.19, 0.156), cartons(DRILL), (6, 4, 3), 0.0016, 0.0014, 5 + l * 3 + i, m, 0.003)
    for x in (-0.2, 0.2):                      # the straps
        y, z = 0.196, 0.428
        ribbon(it, [(x, -y, 0.092), (x, -y - 0.001, 0.26), (x, -y + 0.001, z - 0.004), (x, -y + 0.006, z), (x, 0, z + 0.0015), (x, y - 0.006, z), (x, y - 0.001, z - 0.004), (x, y + 0.001, 0.26), (x, y, 0.092)],
               (1, 0, 0), [(0, -1, 0), (0, -1, 0), (0, -1, 0.3), (0, -0.4, 1), (0, 0, 1), (0, 0.4, 1), (0, 1, 0.3), (0, 1, 0), (0, 1, 0)], 0.015, 0.0008, RUBBER)
    return it


def crate():
    it = Item("crate")
    w, d, h = 0.62, 0.42, 0.40
    r = random.Random(3)
    box(it, (w - 0.05, d - 0.05, h - 0.03), at(0, 0, h / 2), FELT, 0.0)
    n = 4
    ph = (h - 0.012 * 0) / n
    for i in range(n):
        z = ph * (i + 0.5)
        for sy in (-1, 1):
            box(it, (w, 0.016, ph - 0.005), at(r.uniform(-0.001, 0.001), sy * (d / 2 - 0.022), z, 0, 0, r.uniform(-0.002, 0.002)), board((i + (4 if sy > 0 else 0)) % 8), 0.0016, 1.6)
        for sx in (-1, 1):
            box(it, (0.016, d - 0.062, ph - 0.005), at(sx * (w / 2 - 0.024), 0, z), board((i * 3 + 2) % 8), 0.0016, 1.6)
    for i in range(4):
        box(it, (w, d / 4 - 0.005, 0.016), at(0, (i - 1.5) * d / 4, h + 0.007), board((i + 2) % 8), 0.0016, 1.6)
        box(it, (w, d / 4 - 0.005, 0.012), at(0, (i - 1.5) * d / 4, 0.0065), board((i + 5) % 8), 0.0016, 1.6)
    for sx in (-1, 1):                         # corner battens and the two across the lid
        for sy in (-1, 1):
            box(it, (0.05, 0.016, h - 0.004), at(sx * (w / 2 - 0.026), sy * (d / 2 - 0.007), h / 2), board(3 if sx > 0 else 1), 0.0016, 1.6)
        box(it, (0.05, d, 0.015), at(sx * 0.2, 0, h + 0.0225), board(6), 0.0016, 1.6, turn=True)
        x = sx * (w / 2 - 0.014)              # rope handles through the ends
        o = sx * 0.001
        tube(it, curve([(x - sx * 0.01, -0.075, 0.262), (x + o + sx * 0.012, -0.072, 0.258), (x + sx * 0.02, -0.05, 0.222), (x + sx * 0.022, 0, 0.206), (x + sx * 0.02, 0.05, 0.222), (x + o + sx * 0.012, 0.072, 0.258), (x - sx * 0.01, 0.075, 0.262)], 17), 0.0085, SACK, 7)
        for y in (-0.075, 0.075):
            lathe(it, [(0, 0), (0.014, 0), (0.0145, 0.003), (0.0115, 0.0045), (0, 0.0045)], STEEL, 12, at(x + sx * 0.006, y, 0.262, 0, sx * math.pi / 2))
    return it


def tin():
    it = Item("biscuit_tin")
    s, h = 0.245, 0.105

    def rr(size, rad, z, n=6):
        out = []
        for q in range(4):
            cx = (size / 2 - rad) * (1 if q in (0, 3) else -1)
            cy = (size / 2 - rad) * (1 if q in (0, 1) else -1)
            for i in range(n):
                a = math.pi / 2 * (q + i / (n - 1))
                out.append(Vector((cx + rad * math.cos(a), cy + rad * math.sin(a), z)))
        return out
    rings = [rr(s - 0.006, 0.026, 0.0), rr(s, 0.028, 0.002), rr(s, 0.028, h - 0.028)]
    lid = [rr(s + 0.003, 0.029, h - 0.03), rr(s + 0.0055, 0.03, h - 0.029), rr(s + 0.0055, 0.03, h - 0.006), rr(s + 0.001, 0.028, h - 0.001), rr(s - 0.014, 0.024, h), rr(s - 0.02, 0.022, h - 0.002)]
    m = len(rings[0])
    for rs, isl in ((rings, False), (lid, True)):
        vs = [p for r in rs for p in r]
        fs, us = [], []
        for i in range(len(rs) - 1):
            for j in range(m):
                j2 = (j + 1) % m
                fs.append([i * m + j, i * m + j2, (i + 1) * m + j2, (i + 1) * m + j])
                a, b = j / m * 4 % 1.0, (j / m * 4 % 1.0) + 4 / m
                z0 = rs[i][0].z / h
                z1 = rs[i + 1][0].z / h
                if isl and i >= 2:
                    us.append([atlas((9, 0, 0, 0.625, 0.625), 0.5 + p.x / (s + 0.006), 0.5 - p.y / (s + 0.006)) for p in [vs[x] for x in fs[-1]]])
                else:
                    us.append([atlas((9, 0, 0.627, 1, 0.873), u, 1 - v) for u, v in ((a, z0), (b, z0), (b, z1), (a, z1))])
        fs.append(list(range(m))[::-1])
        us.append([atlas(TIN, 0.5 + rs[0][i].x * 2, 0.5 + rs[0][i].y * 2) for i in range(m)][::-1])
        if isl:
            o = (len(rs) - 1) * m
            c = len(vs)
            vs.append(Vector((0, 0, h + 0.0025)))
            for j in range(m):
                f = [o + j, o + (j + 1) % m, c]
                fs.append(f)
                us.append([atlas((9, 0, 0, 0.625, 0.625), 0.5 + vs[x].x / (s + 0.006), 0.5 - vs[x].y / (s + 0.006)) for x in f])
        it.add(vs, fs, us)
    # a fiver caught under the lid
    t = sheet("t", (10, 0.004, 0.004, 0.996, 0.43), 0.11, 0.06, 0.003, 4)
    it.add(xf(t.v, at(0.045, -s / 2 - 0.004, h - 0.036, 0.5, 0.0, 0.25)), t.f, t.uv)
    return it


def tie(it, path, r=0.0028, reg=SACK, closed=True):
    tube(it, path, r, reg, 6, closed)


def around(size, ax, off, o=0.002, z0=0.0, r=0.012, n=3):
    """A cord round a box standing on z0, in the plane across axis ax (0 or 1) at off."""
    w = size[1 - ax] / 2 + o
    h = size[2] + o
    pts = []
    for cy, cz, a0 in ((w - r, h - r, 0), (-w + r, h - r, 1), (-w + r, r - o * 0.5, 2), (w - r, r - o * 0.5, 3)):
        for i in range(n + 1):
            a = math.pi / 2 * (a0 + i / n)
            y, z = cy + r * math.cos(a), cz + r * math.sin(a)
            pts.append(Vector((off, y, z + z0)) if ax == 0 else Vector((y, off, z + z0)))
    return pts


def bow(it, p, s=0.02, reg=SACK, r=0.0026):
    p = Vector(p)
    lathe(it, [(0, 0), (r * 2.4, r), (r * 2.4, r * 3), (0, r * 4)], reg, 8, at(*p))
    for q in (0.4, 2.7, 3.8, 5.6):
        d = Vector((math.cos(q), math.sin(q), 0))
        e = d.cross(Vector((0, 0, 1)))
        if q in (0.4, 2.7):
            tie(it, curve([p + Vector((0, 0, r)), p + d * s + e * s * 0.45 + Vector((0, 0, 0.008)), p + d * s * 1.9 + Vector((0, 0, 0.003)), p + d * s - e * s * 0.45 + Vector((0, 0, 0.006)), p + Vector((0, 0, r))], 13), r * 0.85, reg, False)
        else:
            tie(it, curve([p + Vector((0, 0, r)), p + d * s + e * s * 0.2 + Vector((0, 0, 0.004)), p + d * s * 2.2 + Vector((0, 0, 0.001))], 7), r * 0.85, reg, False)


def cloth_shape(seed, amp=0.006, freq=11.0, flat=True):
    def f(q, p):
        v = Vector((q.x, q.y, q.z)) * freq
        d = amp * ridge(v + Vector((0, 0, v.x * 0.6)), seed) ** 2 + amp * 0.8 * mn.noise(v * 0.5 + Vector((seed, 0, 0)))
        o = Vector((q.x, q.y, max(q.z - 0.02, 0) * 0.8))
        if o.length > 1e-6:
            o.normalize()
        if flat and p.z == 0:
            return Vector((q.x + o.x * d, q.y + o.y * d, 0))
        return q + o * d
    return f


def packet():
    """The dead-drop: a small thing sewn up in oilskin and tied."""
    it = Item("oilskin_packet")
    soft_box(it, (0.205, 0.145, 0.042), OIL, (12, 9, 4), 0.001, 0.001, 4, None, 0.011, 2.2, True, cloth_shape(5.0, 0.004, 24))
    v, f = rbox(0.196, 0.08, 0.003, 0.0012)
    for p in v:
        p.z += 0.004 * mn.noise(Vector((p.x * 20, p.y * 20, 1)))
    lt = Item("t")
    lt.project(v, f, OIL, 2.0, True, False, (0.4, 0.5))
    it.add(xf(lt.v, at(0, -0.029, 0.0425, -0.02)), lt.f, lt.uv)
    tie(it, around((0.212, 0.152, 0.045), 0, 0.012, 0.002, 0, 0.01), 0.0022)
    tie(it, around((0.212, 0.152, 0.045), 1, 0.004, 0.0024, 0, 0.01), 0.0022)
    bow(it, (0.012, 0.004, 0.047), 0.016, SACK, 0.0022)
    return it


def parcel():
    it = Item("parcel")
    s = (0.36, 0.26, 0.2)
    soft_box(it, s, KRAFT, (10, 8, 6), 0.002, 0.003, 21, None, 0.004)
    for y in (0.0,):
        ribbon(it, [Vector((-0.179, y, 0.11)), Vector((-0.1788, y, 0.194))] + [Vector((x * 0.975, y, 0.196 + 0.0008 * math.sin(x * 40))) for x in [-0.179 + 0.0358 * i for i in range(11)]] + [Vector((0.1788, y, 0.194)), Vector((0.179, y, 0.1))], (0, 1, 0), [(-1, 0, 0.2), (-1, 0, 0.4)] + [(0, 0, 1)] * 11 + [(1, 0, 0.4), (1, 0, 0.2)], 0.048, 0.0055, TAPE)
    v, f = rbox(0.105, 0.105, 0.0008)
    us = [[atlas(LABEL, v[i].x / 0.105 + 0.5, 0.5 - v[i].y / 0.105) for i in g] for g in f]
    it.add(xf(v, at(0.09, -0.07, 0.2036, 0, 0, 0.05)), f, us, False)
    for sx in (-1, 1):                         # the folded ends
        v = [Vector((sx * 0.1812, -0.122, 0.012)), Vector((sx * 0.1812, 0.122, 0.012)), Vector((sx * 0.1835, 0.0, 0.135)), Vector((sx * 0.18, -0.122, 0.012)), Vector((sx * 0.18, 0.122, 0.012)), Vector((sx * 0.18, 0.0, 0.135))]
        f = [[0, 1, 2], [3, 5, 4], [0, 2, 5, 3], [2, 1, 4, 5], [1, 0, 3, 4]]
        lt = Item("t")
        lt.project(v, f, KRAFT, 1.6, False, False, (0.5, 0.4))
        it.add(lt.v, lt.f, lt.uv, False)
    return it


def goods():
    """What Mags moves over the marshes: small, heavy, in oilcloth, roped."""
    it = Item("goods")
    s = (0.42, 0.28, 0.22)
    soft_box(it, s, OIL, (14, 10, 8), 0.004, 0.003, 31, None, 0.018, 1.5, True, cloth_shape(8.0, 0.012, 9))
    for off in (-0.1, 0.11):
        tie(it, around((s[0], s[1] + 0.016, s[2] + 0.008), 0, off, 0.004, 0, 0.03, 4), 0.0052)
    tie(it, around((s[0] + 0.016, s[1], s[2] + 0.009), 1, 0.0, 0.004, 0, 0.03, 4), 0.0052)
    for off in (-0.1, 0.11):
        lathe(it, [(0, 0), (0.011, 0.002), (0.012, 0.009), (0.007, 0.014), (0, 0.015)], SACK, 9, at(off, 0, s[2] + 0.004))
    # the lap of the cloth, tucked under the rope
    n, m = 12, 14
    vs, fs, us = [], [], []
    for i in range(n + 1):
        for j in range(m + 1):
            x, y = 0.012 + 0.182 * i / n, (j / m - 0.5) * 0.268
            z = s[2] + 0.0035 + 0.0045 * ridge(Vector((x * 9, y * 9, 0)), 4) - 0.02 * max(0, (x - 0.165) / 0.03) - 0.012 * max(0, (abs(y) - 0.11) / 0.024) + (0.006 * math.sin(y * 34) if i == 0 else 0)
            vs.append(Vector((x + (0.012 * math.sin(y * 21) if i == 0 else 0), y, z)))
    o = len(vs)
    vs += [p - Vector((0, 0, 0.006)) for p in vs]
    for i in range(n):
        for j in range(m):
            f = [i * (m + 1) + j, (i + 1) * (m + 1) + j, (i + 1) * (m + 1) + j + 1, i * (m + 1) + j + 1]
            fs += [f, [q + o for q in f][::-1]]
            u = [atlas(OIL, 0.4 + vs[q].x * 1.5, 0.5 - vs[q].y * 1.5) for q in f]
            us += [u, u[::-1]]
    for j in range(m):
        fs.append([j, j + 1, j + 1 + o, j + o])
        us.append([atlas(OIL, 0.4, 0.5 + 0.01 * k) for k in range(4)])
    it.add(vs, fs, us)
    return it


def deed_box():
    """Havisham's box: a japanned deed tin with brass, half out of its oilcloth."""
    it = Item("havisham_box")
    w, d, h = 0.44, 0.31, 0.215
    box(it, (w, d, h - 0.045), at(0, 0, (h - 0.045) / 2 + 0.004), ENAMEL, 0.006, 1.1, 2, True)
    box(it, (w + 0.007, d + 0.007, 0.05), at(0, 0, h - 0.022), ENAMEL, 0.009, 1.1, 2, True)
    box(it, (w - 0.05, d - 0.05, 0.006), at(0, 0, h + 0.004), ENAMEL, 0.003, 1.1, 1, True)
    for sx in (-1, 1):
        for sy in (-1, 1):                     # brass corners on the lid
            box(it, (0.04, 0.04, 0.02), at(sx * (w / 2 - 0.0155), sy * (d / 2 - 0.0155), h - 0.0045), BRASS, 0.006, 3, 2, True)
    box(it, (0.05, 0.004, 0.05), at(0, -d / 2 - 0.0045, h - 0.045), BRASS, 0.0015, 3)
    box(it, (0.005, 0.002, 0.014), at(0, -d / 2 - 0.007, h - 0.05), RUBBER, 0)
    tube(it, curve([(-0.062, 0, h + 0.006), (-0.06, 0, h + 0.02), (-0.045, 0.002, h + 0.03), (0, 0.003, h + 0.033), (0.045, 0.002, h + 0.03), (0.06, 0, h + 0.02), (0.062, 0, h + 0.006)], 15), 0.0048, BRASS, 8, k=3)
    for sx in (-1, 1):
        box(it, (0.03, 0.024, 0.005), at(sx * 0.062, 0, h + 0.008), BRASS, 0.0015, 3)

    def skirt(q, p):                           # the cloth: pulled down round it, its edge in waves
        o = Vector((q.x, q.y, 0)).normalized()
        a = math.atan2(q.y / d, q.x / w)
        if p.z >= 1.0:
            return q
        amp = 0.006 + 0.012 * p.z
        v = Vector((q.x * 10, q.y * 10, q.z * 5))
        z = q.z * (1 + 0.22 * math.sin(a * 3 + 1) + 0.12 * math.sin(a * 7)) if p.z > 0 else 0.0
        return Vector((q.x, q.y, z)) + o * (amp * ridge(v, 12) + 0.004 * mn.noise(v))
    # (open at the top: the rim is turned in against the tin)
    n = 72
    rows = 7
    vs, fs, us = [], [], []
    for l in range(rows + 2):
        f = min(l, rows) / rows
        for j in range(n):
            a = 2 * math.pi * j / n
            c, s = math.cos(a), math.sin(a)
            e = 7
            x = (w / 2 + 0.008) * math.copysign(abs(c) ** (2 / e), c)
            y = (d / 2 + 0.008) * math.copysign(abs(s) ** (2 / e), s)
            q = skirt(Vector((x, y, 0.118 * f)), Vector((0, 0, min(f, 0.999))))
            if l > rows:
                q = Vector((x * 0.955, y * 0.94, q.z - 0.004))
            vs.append(q)
    for l in range(rows + 1):
        for j in range(n):
            j2 = (j + 1) % n
            fs.append([l * n + j, l * n + j2, (l + 1) * n + j2, (l + 1) * n + j])
            us.append([atlas(OIL, j / n, 0.9 - l * 0.05), atlas(OIL, (j + 1) / n, 0.9 - l * 0.05), atlas(OIL, (j + 1) / n, 0.85 - l * 0.05), atlas(OIL, j / n, 0.85 - l * 0.05)])
    fs.append(list(range(n))[::-1])
    us.append([atlas(OIL, 0.5 + 0.4 * math.cos(2 * math.pi * j / n), 0.5 + 0.4 * math.sin(2 * math.pi * j / n)) for j in range(n)][::-1])
    it.add(vs, fs, us)
    pts = []
    for j in range(40):
        a = 2 * math.pi * j / 40
        c, s = math.cos(a), math.sin(a)
        pts.append(Vector(((w / 2 + 0.017) * math.copysign(abs(c) ** (2 / 7), c), (d / 2 + 0.017) * math.copysign(abs(s) ** (2 / 7), s), 0.07 + 0.006 * math.sin(a * 2))))
    tie(it, pts, 0.004)
    bow(it, (0.1, -d / 2 - 0.02, 0.068), 0.02, SACK, 0.003)
    return it


# =============================================================================================== bags of coin, the clock

def sovereigns():
    it = Item("sovereigns")
    prof = [(0, 0.0), (0.075, 0.0), (0.098, 0.012), (0.108, 0.045), (0.104, 0.085), (0.086, 0.125), (0.056, 0.158), (0.03, 0.176), (0.024, 0.186), (0.03, 0.197), (0.05, 0.214), (0.062, 0.226), (0.058, 0.2275), (0.03, 0.204), (0, 0.196)]

    def bump(p, q):
        z = p.z
        g = 0.12 * math.sin(q * 13 + 1.3 * math.sin(q * 3)) * smooth01(0.11, 0.18, z)
        lump = 0.10 * mn.noise(Vector((math.cos(q) * 2.1, math.sin(q) * 2.1, z * 22))) * (1 - smooth01(0.1, 0.17, z)) * smooth01(0.0, 0.02, z)
        return Vector((p.x * (1 + g + lump) * 1.06, p.y * (1 + g + lump) * 0.94, z + 0.008 * math.sin(q * 2) * smooth01(0.19, 0.22, z)))
    lathe(it, prof, SACK, 40, bump=bump, k=1.5)
    for k in range(3):
        tie(it, [Vector(((0.0285 + 0.001 * k) * math.cos(q), (0.0265 + 0.001 * k) * math.sin(q), 0.1835 + 0.0045 * (k - 1))) for q in [2 * math.pi * i / 16 for i in range(16)]], 0.003)
    tie(it, curve([(0.028, -0.01, 0.186), (0.055, -0.03, 0.165), (0.07, -0.05, 0.13), (0.085, -0.075, 0.11)], 9), 0.0028, SACK, False)
    tie(it, curve([(0.02, -0.02, 0.186), (0.03, -0.055, 0.17), (0.03, -0.08, 0.135)], 7), 0.0028, SACK, False)
    r = random.Random(6)                       # three that got out
    for x, y, t in ((0.13, -0.075, 0.0), (0.105, -0.115, 0.0), (0.116, -0.092, 0.3)):
        lathe(it, [(0, 0), (0.0108, 0), (0.0111, 0.0008), (0.0108, 0.0016), (0, 0.0016)], BRASS, 16, at(x, y, 0.0002 + t * 0.008, t * 0.5, 0, r.uniform(0, 3)), k=4)
    return it


def clock():
    """A carriage clock done up in an old checked cloth: the brass handle and one corner show."""
    it = Item("carriage_clock")
    w, d, h = 0.15, 0.125, 0.185
    box(it, (w - 0.012, d - 0.012, h), at(0, 0, h / 2), BRASS, 0.004, 3, 2, True)
    box(it, (w, d, 0.018), at(0, 0, 0.009), BRASS, 0.004, 3, 2, True)
    box(it, (w, d, 0.016), at(0, 0, h), BRASS, 0.005, 3, 2, True)
    n = 26
    c = Vector((0.0, -d / 2 + 0.0045, 0.112))
    vs = [c] + [c + Vector((0.043 * math.cos(q), 0, 0.043 * math.sin(q))) for q in [2 * math.pi * i / n for i in range(n)]]
    fs = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    it.add(vs, fs, [[atlas(FACE, 0.5 + (vs[i].x) / 0.0925, 0.5 - (vs[i].z - 0.112) / 0.0925) for i in f] for f in fs])
    for sx in (-1, 1):
        tube(it, [(sx * 0.05, 0, h + 0.006), (sx * 0.05, 0, h + 0.03)], 0.0035, BRASS, 7, k=3)
    tube(it, curve([(-0.054, 0, h + 0.03), (-0.04, 0, h + 0.043), (0, 0, h + 0.047), (0.04, 0, h + 0.043), (0.054, 0, h + 0.03)], 11), 0.0052, BRASS, 8, k=3)
    # the cloth: high at the back, fallen open at the front
    rows, m = 13, 64
    vs, fs, us = [], [], []
    for l in range(rows + 1):
        f = l / rows
        for j in range(m):
            a = 2 * math.pi * j / m
            ca, sa = math.cos(a), math.sin(a)
            e = 6
            open_ = max(0.0, -sa) ** 3 * (1 + 0.3 * math.sin(a * 5))
            top = (h + 0.012) * (1 - 0.72 * open_) + 0.01 * math.sin(a * 6)
            z = top * f
            g = 0.012 + 0.012 * ridge(Vector((ca * 2.2, sa * 2.2, z * 7)), 21) + 0.016 * open_ * f * f + 0.012 * (1 - f) ** 4
            x = (w / 2 + g) * math.copysign(abs(ca) ** (2 / e), ca)
            y = (d / 2 + g) * math.copysign(abs(sa) ** (2 / e), sa)
            if f == 1.0 and open_ < 0.5:
                x *= 0.86
                y *= 0.84
                z += 0.004
            vs.append(Vector((x, y, z)))
    inner = len(vs)
    vs += [Vector((p.x * 0.955, p.y * 0.95, p.z)) for p in vs]
    for l in range(rows):
        for j in range(m):
            j2 = (j + 1) % m
            q = [l * m + j, l * m + j2, (l + 1) * m + j2, (l + 1) * m + j]
            u = [atlas(CLOTH, j / m, 0.95 - l * 0.05), atlas(CLOTH, (j + 1) / m, 0.95 - l * 0.05), atlas(CLOTH, (j + 1) / m, 0.9 - l * 0.05), atlas(CLOTH, j / m, 0.9 - l * 0.05)]
            fs += [q, [x + inner for x in q][::-1]]
            us += [u, u[::-1]]
    for j in range(m):                         # the hem
        j2 = (j + 1) % m
        fs.append([rows * m + j, rows * m + j2, rows * m + j2 + inner, rows * m + j + inner])
        us.append([atlas(CLOTH, j / m, 0.28), atlas(CLOTH, (j + 1) / m, 0.28), atlas(CLOTH, (j + 1) / m, 0.27), atlas(CLOTH, j / m, 0.27)])
    fs.append(list(range(m))[::-1])
    us.append([atlas(CLOTH, 0.5 + 0.3 * math.cos(2 * math.pi * j / m), 0.5 + 0.3 * math.sin(2 * math.pi * j / m)) for j in range(m)][::-1])
    it.add(vs, fs, us)
    pts = []
    for j in range(32):
        a = 2 * math.pi * j / 32
        ca, sa = math.cos(a), math.sin(a)
        pts.append(Vector(((w / 2 + 0.0245) * math.copysign(abs(ca) ** (2 / 6), ca), (d / 2 + 0.0245) * math.copysign(abs(sa) ** (2 / 6), sa), 0.034 + 0.003 * math.sin(a * 2))))
    tie(it, pts, 0.003)
    bow(it, (0.045, -d / 2 - 0.0265, 0.031), 0.016, SACK, 0.0026)
    return it


# =============================================================================================== street and hardware things

def cone():
    it = Item("traffic_cone")
    s = 0.37
    vs = []
    v, f = rbox(s, s, 0.034, 0.012, 2)
    for p in v:
        r = math.hypot(p.x, p.y)
        lim = 0.232
        if r > lim:
            p.x *= lim / r
            p.y *= lim / r
        if p.z > 0:
            p.z += 0.008 * (1 - r / 0.23)
    lt = Item("t")
    lt.project(v, f, RUBBER, 1.1, False)
    it.add(xf(lt.v, at(0, 0, 0.017)), lt.f, lt.uv, False)
    H = 0.75
    R = lambda z: 0.132 - (0.132 - 0.027) * (z - 0.036) / (H - 0.036)
    lean = lambda p, q: p + Vector((0.012 * (p.z / H) ** 2, 0.004 * math.sin(p.z * 9), 0)) + Vector((math.cos(q), math.sin(q), 0)) * 0.0035 * mn.noise(Vector((p.x * 9, p.y * 9, p.z * 7)))
    lathe(it, [(0.15, 0.03), (0.146, 0.042), (0.133, 0.05)] + [(R(z), z) for z in (0.1, 0.17, 0.238)], ORANGE, 30, bump=lean, k=0.85)
    lathe(it, [(R(z) + o, z) for z, o in ((0.236, 0), (0.238, 0.0022), (0.3, 0.0022), (0.36, 0.0022), (0.402, 0.0022), (0.404, 0))], WHITE, 30, bump=lean, k=0.85)
    lathe(it, [(R(z), z) for z in (0.402, 0.44, 0.478)], ORANGE, 30, bump=lean, k=0.85)
    lathe(it, [(R(z) + o, z) for z, o in ((0.476, 0), (0.478, 0.0022), (0.53, 0.0022), (0.582, 0.0022), (0.584, 0))], WHITE, 30, bump=lean, k=0.85)
    lathe(it, [(R(z), z) for z in (0.582, 0.65, 0.72, 0.742)] + [(0.026, 0.75), (0.019, 0.749), (0.017, 0.72), (0, 0.7)], ORANGE, 30, bump=lean, k=0.85)
    return it


def lantern():
    """The Lantern Boys' lantern: an old red storm lantern."""
    it = Item("lantern")
    lathe(it, [(0, 0), (0.07, 0), (0.078, 0.006), (0.079, 0.036), (0.07, 0.052), (0.044, 0.06), (0.04, 0.072), (0.05, 0.078), (0.05, 0.084), (0, 0.086)], RED, 26, k=1.0)
    lathe(it, [(0.032, 0.084), (0.047, 0.105), (0.053, 0.13), (0.047, 0.16), (0.036, 0.182), (0.034, 0.19), (0.0, 0.19)], (15, 0.55, 0.02, 0.9, 0.3), 24, k=1.0)
    lathe(it, [(0.05, 0.184), (0.052, 0.19), (0.044, 0.196), (0.04, 0.212), (0.046, 0.22), (0.046, 0.236), (0.028, 0.25), (0.012, 0.254), (0, 0.255)], RED, 24, k=1.0)
    for sx in (-1, 1):
        tube(it, curve([(sx * 0.062, 0, 0.05), (sx * 0.083, 0, 0.072), (sx * 0.088, 0, 0.13), (sx * 0.082, 0, 0.196), (sx * 0.06, 0, 0.226), (sx * 0.04, 0, 0.229)], 15), 0.0085, RED, 9, k=1.0)
    for z, r in ((0.112, 0.0525), (0.158, 0.0505)):
        tube(it, [Vector((r * math.cos(q) * 1.06, r * math.sin(q) * 1.06, z)) for q in [2 * math.pi * i / 24 for i in range(24)]], 0.0016, STEEL, 5, True)
    for q in (0.8, 2.35, 3.95, 5.5):
        tube(it, curve([(0.05 * math.cos(q), 0.05 * math.sin(q), 0.082), (0.0575 * math.cos(q), 0.0575 * math.sin(q), 0.13), (0.049 * math.cos(q), 0.049 * math.sin(q), 0.188)], 8), 0.0015, STEEL, 5)
    tube(it, curve([(-0.09, 0, 0.176), (-0.105, 0.012, 0.23), (-0.075, 0.03, 0.3), (0, 0.036, 0.326), (0.075, 0.03, 0.3), (0.105, 0.012, 0.23), (0.09, 0, 0.176)], 25), 0.0022, STEEL, 6)
    lathe(it, [(0, 0), (0.013, 0), (0.014, 0.006), (0.01, 0.01), (0, 0.01)], BRASS, 14, at(0.045, -0.03, 0.057, 0.3, 0.3))
    return it


def torch():
    """Rubber hand torch. It stands on its tail, the lens upwards: scripts/torch.gd lays it along the beam."""
    it = Item("torch", False)
    pr = [(0, -0.098), (0.013, -0.098), (0.0175, -0.094)]
    for i in range(9):
        z = -0.088 + i * 0.0135
        pr += [(0.0178, z), (0.0192, z + 0.002), (0.0192, z + 0.008), (0.0178, z + 0.01)]
    pr += [(0.0185, 0.036), (0.022, 0.044), (0.03, 0.058), (0.0325, 0.066), (0.0325, 0.088), (0.031, 0.092), (0.0285, 0.092), (0.0275, 0.089)]
    lathe(it, pr, RUBBER, 22, k=1.6)
    lathe(it, [(0.0276, 0.089), (0.02, 0.0885), (0, 0.0882)], WHITE, 22, k=2)
    lathe(it, [(0.0092, 0.0884), (0.0102, 0.0896), (0.0065, 0.0905), (0, 0.0906)], BRASS, 12)
    box(it, (0.013, 0.008, 0.024), at(0, -0.0205, 0.018), RED, 0.003, 3, 2, True)
    tube(it, curve([(0.0, 0.004, -0.097), (0.006, 0.014, -0.112), (0.0, 0.03, -0.135), (-0.008, 0.02, -0.125), (0.0, 0.006, -0.099)], 14), 0.0014, RUBBER, 5)
    return it


def lamp_torch():
    """The big lamp torch, held by the handle over its battery box: origin in the handle, lens towards +Z (up here)."""
    it = Item("lantern_torch", False)
    y = 0.062                                  # the body under the handle; -Y is up in the hand
    box(it, (0.082, 0.082, 0.15), at(0, y, -0.012), RED, 0.012, 1.2, 2, True)
    box(it, (0.086, 0.03, 0.12), at(0, y + 0.032, -0.012), RUBBER, 0.008, 1.2, 2, True)
    m = at(0, y, 0.062)
    lathe(it, [(0.036, 0), (0.04, 0.012), (0.058, 0.03), (0.066, 0.04), (0.068, 0.058), (0.064, 0.063), (0.059, 0.063), (0.057, 0.058)], RUBBER, 28, m)
    lathe(it, [(0.0572, 0.058), (0.045, 0.0565), (0.02, 0.056), (0, 0.056)], WHITE, 28, m, 2)
    lathe(it, [(0.017, 0.056), (0.019, 0.0585), (0.012, 0.06), (0, 0.0602)], BRASS, 14, m)
    tube(it, curve([(0, y - 0.036, 0.055), (0, 0.004, 0.052), (0, -0.001, 0.03), (0, 0, 0), (0, 0.001, -0.04), (0, 0.006, -0.062), (0, y - 0.036, -0.066)], 21), 0.0115, RUBBER, 10)
    box(it, (0.013, 0.008, 0.02), at(0, -0.0125, 0.02), RED, 0.003, 3, 1, True)
    return it


def batteries():
    """Two fat cells on a card."""
    it = Item("batteries")
    box(it, (0.1, 0.135, 0.0016), at(0, 0, 0.001), ORANGE, 0.0004, 1.6)
    v, f = rbox(0.094, 0.034, 0.0006)
    it.add(xf(v, at(0, 0.046, 0.0023)), f, [[atlas((6, 0.76, 0.12, 0.99, 0.32), v[i].x / 0.094 + 0.5, 0.5 - v[i].y / 0.034) for i in g] for g in f], False)
    for sx in (-1, 1):
        m = at(sx * 0.0215, 0.022, 0.0185, math.pi / 2)
        lathe(it, [(0, -0.0045), (0.0155, -0.0045), (0.0165, -0.003), (0.0165, 0.018)], RED, 20, m)
        lathe(it, [(0.0166, 0.018), (0.0166, 0.052), (0.0155, 0.0545), (0.012, 0.055)], ENAMEL, 20, m)
        lathe(it, [(0.013, 0.0545), (0.005, 0.0552), (0.0048, 0.0585), (0, 0.0588)], STEEL, 14, m)
    return it


def spoil():
    """Turned earth: the hole a buried thing is lifted from."""
    it = Item("dug_earth")
    rings, seg = 9, 34
    vs, fs, us = [], [], []
    for i in range(rings + 1):
        f = i / rings
        for j in range(seg):
            q = 2 * math.pi * j / seg
            r = 0.52 * f * (1 + 0.16 * mn.noise(Vector((math.cos(q) * 1.4, math.sin(q) * 1.4, 2))))
            x, y = r * math.cos(q) * 1.12, r * math.sin(q) * 0.9
            rim = math.exp(-((f - 0.62) / 0.2) ** 2)
            z = (0.115 + 0.05 * mn.noise(Vector((x * 5, y * 5, 6)))) * rim * (1 + 0.3 * math.sin(q)) + 0.026 * mn.noise(Vector((x * 17, y * 17, 1))) * (1 - f ** 4)
            z += 0.012 * (1 - f)
            if i == rings:
                z = -0.06
            vs.append(Vector((x, y, z)))
    for i in range(rings):
        for j in range(seg):
            j2 = (j + 1) % seg
            q = [i * seg + j, i * seg + j2, (i + 1) * seg + j2, (i + 1) * seg + j]
            if i == 0:
                q = [q[0], q[2], q[3]]
            fs.append(q)
            us.append([atlas(EARTH, 0.5 + vs[x].x * 0.72, 0.5 - vs[x].y * 1.08) for x in q])
    it.add(vs, fs, us)
    r = random.Random(2)
    for k in range(16):
        q = r.uniform(0, 6.28)
        d = r.uniform(0.2, 0.52)
        s = r.uniform(0.018, 0.05)
        v, f = rbox(s, s * r.uniform(0.6, 0.9), s * 0.7, s * 0.22, 1)
        lt = Item("t")
        lt.project(v, f, EARTH, 2.0, False, False, (r.random(), r.random()))
        g = min(vs, key=lambda p: (p.x - d * math.cos(q)) ** 2 + (p.y - d * math.sin(q)) ** 2)
        it.add(xf(lt.v, at(d * math.cos(q), d * math.sin(q), max(g.z, 0) + s * 0.2, r.uniform(0, 1), r.uniform(0, 1), r.uniform(0, 3))), lt.f, lt.uv, False)
    return it


BUILD = [
    ("holdall", lambda: holdall("holdall", CANVAS), 0.09), ("holdall_held", lambda: holdall("holdall_held", CANVAS, True), 0.09),
    ("holdall_notes", lambda: holdall("holdall_notes", OLIVE, False, True), 0.09), ("holdall_notes_held", lambda: holdall("holdall_notes_held", OLIVE, True, True), 0.09),
    ("traffic_cone", cone, 0.2), ("trainers_box", lambda: carton("trainers_box", SHOE, (0.5, 0.36, 0.34), 3), 0.05),
    ("drills_box", lambda: carton("drills_box", DRILL, (0.44, 0.33, 0.28), 6), 0.05), ("pallet_drills", pallet, 0.12),
    ("cash", cash, 0.35), ("ledger", ledger, 0.3), ("crate", crate, 0.25), ("biscuit_tin", tin, 0.2), ("sovereigns", sovereigns, 0.12),
    ("carriage_clock", clock, 0.1), ("havisham_box", deed_box, 0.12), ("oilskin_packet", packet, 0.1), ("parcel", parcel, 0.06), ("goods", goods, 0.1),
    ("lantern", lantern, 0.15), ("torch", torch, 0.25), ("lantern_torch", lamp_torch, 0.2), ("batteries", batteries, 0.2),
    ("watch", watch, 0.65), ("note", lambda: sheet("note", NOTE, 0.15, 0.15, 0.008, 1), 0.12), ("map_page", lambda: sheet("map_page", MAP, 0.21, 0.21, 0.012, 2), 0.12),
    ("debt_paper", lambda: sheet("debt_paper", SHEET, 0.2, 0.2, 0.009, 5), 0.12), ("key", key, 0.3), ("dug_earth", spoil, 0.3),
]


def shade(me, ground):
    """Soft shadow in the corners, worked out with rays and kept in the vertex colour."""
    pts = [v.co.copy() for v in me.vertices]
    tree = BVHTree.FromPolygons(pts, [list(p.vertices) for p in me.polygons])
    size = max(max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3))
    reach = min(0.45 * size, 0.16)
    n = 40
    dirs = []
    for i in range(n):
        z = 1 - (i + 0.5) / n
        q = i * 2.399963
        r = math.sqrt(1 - z * z)
        dirs.append(Vector((r * math.cos(q), r * math.sin(q), z)))
    at_ = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    for v in me.vertices:
        nn = v.normal
        rot = Vector((0, 0, 1)).rotation_difference(nn)
        got, wt = 0.0, 0.0
        o = v.co + nn * 0.0012
        for d in dirs:
            e = rot @ d
            w = d.z
            wt += w
            h = tree.ray_cast(o, e, reach)
            dist = h[3] if h[0] is not None else None
            if ground and e.z < -0.01:
                g = o.z / -e.z
                if g < reach and (dist is None or g < dist):
                    dist = max(g, 0.0)
            if dist is not None:
                got += w * (1 - dist / reach) ** 0.7
        c = 1.0 - 0.8 * got / wt
        c = max(0.16, c) ** 1.15
        at_.data[v.index].color = (c, c, c, 1.0)
    me.color_attributes.active_color = at_
    me.color_attributes.render_color_index = 0


def make(it, mat, coll):
    me = bpy.data.meshes.new(it.name)
    me.from_pydata(it.v, [], it.f)
    uv = me.uv_layers.new(name="UVMap")
    k = 0
    for u in it.uv:
        for q in u:
            uv.data[k].uv = q
            k += 1
    for p, s in zip(me.polygons, it.sm):
        p.use_smooth = True
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()                   # an open sheet has no inside: it is told which way is up
    for i in range(it.paper):
        if (bm.faces[i].normal.z > 0) != (i % 2 == 0):
            bm.faces[i].normal_flip()
    bm.to_mesh(me)
    bm.free()
    me.validate()
    me.set_sharp_from_angle(angle=math.radians(38))
    me.materials.append(mat)
    me.update()
    shade(me, it.ground)
    ob = bpy.data.objects.new(it.name, me)
    coll.objects.link(ob)
    return ob


def far(ob, ratio, coll):
    o = ob.copy()
    o.data = ob.data.copy()
    o.name = ob.name + "_far"
    o.data.name = o.name
    coll.objects.link(o)
    md = o.modifiers.new("d", "DECIMATE")
    md.ratio = ratio
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    o.modifiers.clear()
    o.data = me
    me.name = o.name
    me.validate()
    return o


def save_image(name, arr, path, q):
    h, w, _ = arr.shape
    im = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = arr[::-1]
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = path
    im.file_format = "JPEG"
    im.save(filepath=path, quality=q)
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    print("ITEMS blender", bpy.app.version_string, flush=True)
    paths = [os.path.join(OUT, "items_%s.jpg" % s) for s in ("col", "nrm", "orm")]
    if not ONLY or not os.path.exists(paths[0]):
        col, nrm, orm = tex.maps(tex.build())
        save_image("c", col, paths[0], 90)
        save_image("n", nrm, paths[1], 92)
        save_image("o", orm, paths[2], 88)
        print("ITEMS textures", [os.path.getsize(p) // 1024 for p in paths], "KB", flush=True)
    mat = bpy.data.materials.new("items")
    coll = bpy.context.scene.collection
    obs = {}
    total = [0, 0]
    for name, fn, ratio in BUILD:
        if ONLY and name not in ONLY:
            continue
        ob = make(fn(), mat, coll)
        fo = far(ob, ratio, coll)
        obs[name] = ob
        t = [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (ob, fo)]
        total[0] += t[0]
        total[1] += t[1]
        d = ob.dimensions
        print("ITEM %-20s %5d tris, far %4d   %.3f x %.3f x %.3f m" % (name, t[0], t[1], d.x, d.y, d.z), flush=True)
    print("ITEMS total %d near, %d far" % tuple(total), flush=True)
    if not ONLY:
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "items.glb"), export_format="GLB", export_yup=True, export_apply=False, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_image_format="NONE", export_tangents=False)
        print("ITEMS glb %d KB" % (os.path.getsize(os.path.join(OUT, "items.glb")) // 1024), flush=True)
    if PREVIEW:
        preview(obs, mat, paths)


def preview(obs, mat, paths):
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 3
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 760
    sc.render.resolution_y = 560
    sc.view_settings.view_transform = "AgX"
    mat.use_nodes = True
    nt = mat.node_tree
    bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    ims = []
    for p, cs in zip(paths, ("sRGB", "Non-Color", "Non-Color")):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(p)
        n.image.colorspace_settings.name = cs
        ims.append(n)
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.blend_type = "MULTIPLY"
    mx.inputs[0].default_value = 1.0
    nt.links.new(ims[0].outputs[0], mx.inputs[6])
    nt.links.new(vc.outputs[0], mx.inputs[7])
    nt.links.new(mx.outputs[2], bs.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(ims[1].outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    sp = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(ims[2].outputs[0], sp.inputs[0])
    nt.links.new(sp.outputs[1], bs.inputs["Roughness"])
    nt.links.new(sp.outputs[2], bs.inputs["Metallic"])
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.66, 0.82, 1)
    bg.inputs[1].default_value = 0.55
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = 0.02
    sun.data.color = (1, 0.95, 0.86)
    sun.rotation_euler = (0.85, 0.12, -0.6)
    sc.collection.objects.link(sun)
    gm = bpy.data.materials.new("g")
    gm.use_nodes = True
    g = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    g.inputs["Base Color"].default_value = (0.2, 0.2, 0.19, 1)
    g.inputs["Roughness"].default_value = 0.95
    bpy.ops.mesh.primitive_plane_add(size=60)
    plane = bpy.context.object
    plane.data.materials.append(gm)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 60
    for o in sc.collection.objects:
        if o.name.endswith("_far"):
            o.hide_render = True
    for name, ob in obs.items():
        for o in obs.values():
            o.hide_render = o != ob
        c = sum((Vector(b) for b in ob.bound_box), Vector()) / 8
        r = max(ob.dimensions)
        plane.location.z = min(b[2] for b in ob.bound_box) - (0.0 if name not in ("torch", "lantern_torch") else 0.002)
        d = Vector((-0.55, -1.0, 0.62)).normalized()
        cam.location = c + d * r * 2.35
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(PREVIEW, name + ".png")
        bpy.ops.render.render(write_still=True)
        print("PREVIEW", name, flush=True)


try:
    main()
    print("ITEMS DONE", flush=True)
except Exception:
    import traceback
    traceback.print_exc()
    print("ITEMS FAILED", flush=True)
