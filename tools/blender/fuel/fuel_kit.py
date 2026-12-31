# Fuel station kit for Medway Drive: one invented British brand, three sizes.
#   blender-launcher.exe --background --python fuel_kit.py -- <log file> [notex]
# Writes beside itself: textures/*.png, fuel_station.glb (S, M, L ready made, three levels of detail), fuel_parts.glb (the loose
# parts, near only), fuel_layout.json (price digits, collision boxes, lamps, triangles; Godot axes). The glb files hold material names
# only: fuel_station.gd makes the materials from textures/. To rename the firm change BRAND here, run again, and change BRAND there.
# Axes while building: x along the road, y away from the road (the shop is at the back), z up; metres. Origin: ground, canopy centre.
import bpy, sys, os, math, json, traceback, time, ctypes

BRAND = "Fuel's Gold"

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fuel_tex as T

MATS = ("fuel_trim", "fuel_brand", "fuel_glass", "fuel_decal")
DECALS = {"oil1", "oil2", "oil3", "patch", "tyre", "hatch", "line", "lane", "arrow", "cover1", "cover2", "drain"}
LOD = 0                      # 0 near, 1 middle, 2 far
CLEAR, FASCIA = 4.8, 1.0     # headroom under the canopy, height of its edge
RIM = 0.4                    # the canopy edge stands this far outside its decks


def near(): return LOD == 0
def far(): return LOD == 2


def uvs(tex, f=(0, 0, 1, 1), length=1.0, off=0.0, flip=False):
    """Corners bottom left, bottom right, top right, top left of a cell, or of a strip of the given length in metres."""
    if tex in T.STRIPS:
        y, h = T.STRIPS[tex]
        u0, u1 = off * T.PXM / T.N, (off + length) * T.PXM / T.N
        i = {"led": 8.0, "fascia": 1.5}.get(tex, 3.0)      # keep clear of the strips beside it
        a, b = y + i, y + h - i
        v0, v1 = 1 - (b - f[1] * (b - a)) / T.N, 1 - (b - f[3] * (b - a)) / T.N
        return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)] if not flip else [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
    if tex in T.BRAND_CELLS:
        (x, y, w, h), W, H = T.BRAND_CELLS[tex], T.BRAND_W, T.BRAND_H
    else:
        (x, y, w, h), W, H = T.CELLS[tex], T.N, T.N
    i = 24.0 if tex == "asph" else 3.0
    X = lambda q: (x + i + q * (w - 2 * i)) / W
    Y = lambda q: 1 - (y + h - i - q * (h - 2 * i)) / H
    return [(X(f[0]), Y(f[1])), (X(f[2]), Y(f[1])), (X(f[2]), Y(f[3])), (X(f[0]), Y(f[3]))]


def matof(tex):
    return 1 if tex in T.BRAND_CELLS else 3 if tex in DECALS else 0


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a):
    l = math.sqrt(sum(c * c for c in a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


class Mesh:
    def __init__(s):
        s.f = []          # (points, uvs, normals, material)

    def face(s, p, uv, mat=0, n=None):
        if n is None:
            k = norm(cross(sub(p[1], p[0]), sub(p[-1], p[0])))
            n = [k] * len(p)
        s.f.append((list(p), list(uv), n, mat))

    def quad(s, a, b, c, d, tex, f=(0, 0, 1, 1), mat=None, n=None, off=None, turn=0):
        """a..d: bottom left, bottom right, top right, top left as seen. A strip runs along the longer side."""
        if tex in T.STRIPS:
            l1, l2 = math.dist(a, b), math.dist(a, d)
            off = (a[0] * 0.37 + a[1] * 0.53 + a[2] * 0.71) % 7.0 if off is None else off
            uv = uvs(tex, f, l1, off) if l1 >= l2 else uvs(tex, f, l2, off, True)
        else:
            uv = uvs(tex, f)
            uv = uv[turn:] + uv[:turn]
        s.face((a, b, c, d), uv, matof(tex) if mat is None else mat, n)

    def box(s, cx, cy, z, w, d, h, tex, faces="FBLRT", tx=None, uv=None):
        """F faces the road (-y), B the back, L -x, R +x, T up, D down."""
        x0, x1, y0, y1, z1 = cx - w / 2, cx + w / 2, cy - d / 2, cy + d / 2, z + h
        P = {"F": ((x0, y0, z), (x1, y0, z), (x1, y0, z1), (x0, y0, z1)), "B": ((x1, y1, z), (x0, y1, z), (x0, y1, z1), (x1, y1, z1)),
             "L": ((x0, y1, z), (x0, y0, z), (x0, y0, z1), (x0, y1, z1)), "R": ((x1, y0, z), (x1, y1, z), (x1, y1, z1), (x1, y0, z1)),
             "T": ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)), "D": ((x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z))}
        for k in faces:
            s.quad(*P[k], (tx or {}).get(k, tex), (uv or {}).get(k, (0, 0, 1, 1)))

    def ring(s, w, d, r, seg):
        out = []
        for cx, cy, a0 in ((w / 2 - r, -d / 2 + r, -90), (w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180)):
            for i in range(seg + 1):
                a = math.radians(a0 + 90 * i / seg)
                out.append(((cx + r * math.cos(a), cy + r * math.sin(a)), (math.cos(a), math.sin(a))))
        return out

    def rprism(s, cx, cy, z, w, d, h, r, seg, tex, top=None, f=(0, 0, 1, 1), topf=(0, 0, 1, 1)):
        """An upright block with rounded corners and smooth sides."""
        R, u = s.ring(w, d, r, seg), 0.0
        for (p, n), (q, m) in zip(R, R[1:] + R[:1]):
            l = math.dist(p, q)
            if l < 1e-5:
                continue
            uv = uvs(tex, f, l, u); u += l
            s.face(((cx + p[0], cy + p[1], z), (cx + q[0], cy + q[1], z), (cx + q[0], cy + q[1], z + h), (cx + p[0], cy + p[1], z + h)), uv, matof(tex),
                   [(n[0], n[1], 0), (m[0], m[1], 0), (m[0], m[1], 0), (n[0], n[1], 0)])
        if top:
            Q = uvs(top, topf, w)
            (u0, v0), (u1, v1) = Q[0], Q[2]
            s.face([(cx + p[0], cy + p[1], z + h) for p, _ in R], [(u0 + (u1 - u0) * (p[0] / w + 0.5), v0 + (v1 - v0) * (p[1] / d + 0.5)) for p, _ in R], matof(top))

    def tube(s, pts, r, n, tex, r2=None, cap=False):
        """A smooth pipe along points."""
        r2, rings, up, u = r if r2 is None else r2, [], None, 0.0
        for i, p in enumerate(pts):
            t = norm(sub(pts[min(i + 1, len(pts) - 1)], pts[max(i - 1, 0)]))
            if up is None:
                up = (0, 1, 0) if abs(t[1]) < 0.8 else (1, 0, 0)
            a = norm(cross(t, up)); b = cross(a, t); up = norm(cross(a, t)) if abs(sum(x * y for x, y in zip(up, t))) < 0.95 else up
            q = r + (r2 - r) * i / (len(pts) - 1)
            rings.append([((p[0] + q * (a[0] * math.cos(k) + b[0] * math.sin(k)), p[1] + q * (a[1] * math.cos(k) + b[1] * math.sin(k)), p[2] + q * (a[2] * math.cos(k) + b[2] * math.sin(k))),
                           (a[0] * math.cos(k) + b[0] * math.sin(k), a[1] * math.cos(k) + b[1] * math.sin(k), a[2] * math.cos(k) + b[2] * math.sin(k))) for k in [2 * math.pi * j / n for j in range(n)]])
        for i in range(len(pts) - 1):
            l = math.dist(pts[i], pts[i + 1])
            for j in range(n):
                A, B, Cc, D = rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j]
                fv = (0, j / n, 1, (j + 1) / n)
                uv = uvs(tex, fv, l, u, True)
                uv = [uv[0], uv[3], uv[2], uv[1]] if False else [uv[0], uv[1], uv[2], uv[3]]
                pts4, k = (A[0], B[0], Cc[0], D[0]), [A[1], B[1], Cc[1], D[1]]
                g = cross(sub(pts4[1], pts4[0]), sub(pts4[3], pts4[0]))
                if sum(x * y for x, y in zip(g, A[1])) < 0:
                    pts4, k, uv = pts4[::-1], k[::-1], uv[::-1]
                s.face(pts4, uv, matof(tex), k)
            u += l
        if cap:
            e = rings[-1]; t = norm(sub(pts[-1], pts[-2])); q = [x[0] for x in e]
            if sum(x * y for x, y in zip(cross(sub(q[1], q[0]), sub(q[2], q[0])), t)) < 0:
                q = q[::-1]
            c = uvs(tex, (0, 0.4, 1, 0.6), 0.05)
            s.face(q, [c[i % 4] for i in range(n)], matof(tex), [t] * n)

    def decal(s, cx, cy, w, d, tex, ang=0.0, z=0.012, f=(0, 0, 1, 1)):
        c, k = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        P = [(cx + x * c - y * k, cy + x * k + y * c, z) for x, y in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]
        s.quad(*P, tex, f)

    def add(s, o, x=0.0, y=0.0, z=0.0, ang=0.0):
        c, k = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        for p, uv, n, m in o.f:
            s.f.append(([(x + a[0] * c - a[1] * k, y + a[0] * k + a[1] * c, z + a[2]) for a in p], uv, [(a[0] * c - a[1] * k, a[0] * k + a[1] * c, a[2]) for a in n], m))

    def tris(s): return sum(len(p) - 2 for p, _, _, _ in s.f)

    def bounds(s):
        q = [a for p, _, _, _ in s.f for a in p]
        return [min(a[i] for a in q) for i in range(3)] + [max(a[i] for a in q) for i in range(3)]

    def obj(s, name):
        """Blender mesh; equal corners are shared by the exporter."""
        v, idx, fs = [], {}, []
        for p, _, _, _ in s.f:
            q = []
            for a in p:
                k = (round(a[0], 5), round(a[1], 5), round(a[2], 5))
                if k not in idx:
                    idx[k] = len(v); v.append(k)
                q.append(idx[k])
            fs.append(q)
        good = [i for i, q in enumerate(fs) if len(set(q)) == len(q)]
        me = bpy.data.meshes.new(name); me.from_pydata(v, [], [fs[i] for i in good])
        ul = me.uv_layers.new(name="UVMap")
        used = sorted({s.f[i][3] for i in good})
        for m in used:
            me.materials.append(material(MATS[m]))
        L, N = 0, []
        for pi, i in enumerate(good):
            _, uv, n, m = s.f[i]
            me.polygons[pi].material_index = used.index(m); me.polygons[pi].use_smooth = True
            for a, b in zip(uv, n):
                ul.data[L].uv = a; N.append(b); L += 1
        me.normals_split_custom_set(N)
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        return ob


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        if name == "fuel_glass" or name == "fuel_decal":
            m.surface_render_method = "BLENDED"
    return m


# ================================================================================================= the pump
def pump():
    """One dispenser, both sides alike, four hoses a side. The long side runs along the island."""
    m = Mesh()
    if far():
        m.box(0, 0, 0, 1.24, 0.58, 2.10, "pumpS", "LRT", {"T": "dark"}); m.box(0, 0, 2.10, 0.34, 0.07, 0.37, "gold", "FBLRT")
        for s, a in ((1, 0), (-1, 180)):
            q = Mesh(); q.quad((-0.62, -0.29, 0), (0.62, -0.29, 0), (0.62, -0.29, 2.10), (-0.62, -0.29, 2.10), "pumpF"); m.add(q, ang=a)
        return m
    m.box(0, 0, 0, 1.30, 0.62, 0.12, "rubber")
    split = 340 / 512.0                        # the texture's belt: lower body below, head above
    lo, hi = 0.12, 0.12 + 1.93 * split
    for a in (0, 180):
        q = Mesh()
        q.quad((-0.6, -0.27, lo), (0.6, -0.27, lo), (0.6, -0.27, hi), (-0.6, -0.27, hi), "pumpF", (0, 0, 1, split))
        q.quad((-0.6, -0.27, hi), (0.6, -0.27, hi), (0.6, -0.20, 2.05), (-0.6, -0.20, 2.05), "pumpF", (0, split, 1, 1))       # head leans back
        q.quad((0.6, -0.27, lo), (0.6, 0.27, lo), (0.6, 0.27, hi), (0.6, -0.27, hi), "pumpS", (0, 0, 1, split))
        q.quad((0.6, -0.27, hi), (0.6, 0.27, hi), (0.6, 0.20, 2.05), (0.6, -0.20, 2.05), "pumpS", (0, split, 1, 1))
        if near():
            # bezel round the sale screen and hood over it
            for x0, x1, z0, z1 in ((-0.53, 0.21, 1.965, 1.99), (-0.53, 0.21, 1.655, 1.675)):
                q.box((x0 + x1) / 2, -0.255, z0, x1 - x0, 0.05, z1 - z0, "steel", "FTDLR")
            q.box(0, -0.275, hi - 0.012, 1.22, 0.05, 0.035, "gold", "FTDLR")
            for i in range(4):
                x = -0.6 + 1.2 * (18 + i * 72 + 34) / 320.0
                q.add(nozzle(i), x, -0.27, 0)
                q.add(hose(i), x, -0.27, 0)
            for i in range(3):                 # fins between the nozzle bays
                q.box(-0.6 + 1.2 * (18 + i * 72 + 70) / 320.0, -0.31, 0.66, 0.02, 0.08, 0.56, "dark", "FLRT")
            q.box(0, -0.31, 0.62, 1.12, 0.09, 0.035, "steel", "FLRTD")          # drip lip
        else:
            for i in range(4):
                x = -0.6 + 1.2 * (18 + i * 72 + 34) / 320.0
                q.box(x, -0.36, 0.72, 0.08, 0.17, 0.42, ("lab0", "gold", "rubber", "gold")[i], "FLRT")
                if i % 2 == 0:
                    q.quad((x + 0.10, -0.42, 0.42), (x + 0.15, -0.42, 0.42), (x + 0.15, -0.34, 1.36), (x + 0.10, -0.34, 1.36), "rubber")
        m.add(q, ang=a)
    # roof with the hose mast, and the pump number standing on it
    m.box(0, 0, 2.05, 1.26, 0.46, 0.05, "dark", "FBLRTD")
    if near():
        for s in (-1, 1):
            m.box(0, s * 0.27, 2.0, 1.16, 0.10, 0.07, "steel", "FBLRTD")
    m.box(0, 0, 2.10, 0.10, 0.06, 0.05, "steel", "FBLR")
    m.box(0, 0, 2.15, 0.34, 0.07, 0.32, "gold", "LRTD")
    return m


def nozzle(i):
    """Hanging in its bay, spout down in the boot; grade colour on the grip."""
    m = Mesh(); col = ("lab0", "gold", "rubber", "gold")[i]
    f = {k: (0.02, 0.05, 0.12, 0.95) for k in "FBLRTD"} if i == 0 else None
    m.box(0, -0.055, 0.70, 0.12, 0.11, 0.15, "rubber", "FLRTD")                                       # boot
    m.box(0, -0.105, 0.86, 0.055, 0.075, 0.20, col, "FBLRTD", uv=f)                                    # grip
    m.box(0, -0.085, 1.05, 0.07, 0.10, 0.075, "steel", "FBLRTD")                                       # body
    m.tube([(0, -0.07, 1.06), (0, -0.055, 0.95), (0, -0.05, 0.80)], 0.016, 5, "steel")                   # spout
    m.tube([(0, -0.14, 1.08), (0, -0.178, 1.0), (0, -0.172, 0.90), (0, -0.14, 0.85)], 0.008, 3, "steel")  # guard
    return m


def hose(i):
    """Leaves the pump under the belt beside its bay, hangs in a loop, comes up to the foot of the grip."""
    m = Mesh(); P, n = [], 14
    a, b, c, d = (0.118, -0.03, 1.375), (0.150, -0.42, 1.30), (0.135, -0.36, -0.28), (0.0, -0.105, 0.87)
    m.box(0.118, -0.03, 1.352, 0.045, 0.05, 0.045, "steel", "FLRD")
    for k in range(n + 1):
        t = k / n; w = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3)
        P.append(tuple(sum(w[j] * q[ax] for j, q in enumerate((a, b, c, d))) for ax in range(3)))
    m.tube(P, 0.0145, 5, "rubber")
    return m


def number(m, x, y, z, n, h=0.30):
    """Pump number on both faces of its flag."""
    s = str(n); w = 0.32 / 2
    for a in (0, 180):
        q = Mesh()
        cs = [-w / 2, w / 2] if len(s) > 1 else [0]
        if len(s) == 1:
            q.quad((-w, -0.036, z), (w, -0.036, z), (w, -0.036, z + h), (-w, -0.036, z + h), "num" + s)
        else:
            for ch, cx in zip(s, cs):
                q.quad((cx - w / 2, -0.036, z), (cx + w / 2, -0.036, z), (cx + w / 2, -0.036, z + h), (cx - w / 2, -0.036, z + h), "num" + ch, (0.16, 0, 0.84, 1))
        m.add(q, x, y, 0, a)


# ================================================================================================= forecourt furniture
def island(l):
    m = Mesh(); w = 1.3
    if far():
        m.box(0, 0, 0, l, w, 0.15, "kerb"); return m
    m.rprism(0, 0, 0, l, w, 0.15, 0.45, 4 if near() else 2, "kerb")
    R = m.ring(l, w, 0.45, 4 if near() else 2)         # top: kerb edge stones and a concrete fill
    inner = m.ring(l - 0.3, w - 0.3, 0.32, 4 if near() else 2)
    u = 0
    for (p, _), (q, _), (r, _), (s, _) in zip(R, R[1:] + R[:1], inner[1:] + inner[:1], inner):
        d = math.dist(p, q); m.face(((*p, 0.15), (*q, 0.15), (*r, 0.15), (*s, 0.15)), uvs("kerb", (0, 0.1, 1, 0.9), d, u), 0); u += d
    uv = uvs("conc1", (0.05, 0.3, 0.95, 0.55)); (u0, v0), (u1, v1) = uv[0], uv[2]
    m.face([(*p, 0.15) for p, _ in inner], [(u0 + (u1 - u0) * (p[0] / l + 0.5), v0 + (v1 - v0) * (p[1] / w + 0.5)) for p, _ in inner], 0)
    return m


def bollard():
    m = Mesh()
    if near():
        m.tube([(0, 0, 0), (0, 0, 0.98)], 0.075, 8, "hazard"); m.tube([(0, 0, 0.98), (0, 0, 1.02)], 0.075, 8, "steel", 0.05, True)
    else:
        m.box(0, 0, 0, 0.13, 0.13, 1.02, "hazard")
    return m


def hoop():
    """Bent steel guard at the end of an island, across it."""
    m = Mesh()
    if near():
        P = [(0, -0.42, 0.1), (0, -0.42, 0.62), (0, -0.36, 0.78), (0, -0.22, 0.85), (0, 0.22, 0.85), (0, 0.36, 0.78), (0, 0.42, 0.62), (0, 0.42, 0.1)]
        m.tube(P, 0.05, 6, "hazard")
    else:
        m.box(0, -0.42, 0.1, 0.1, 0.1, 0.75, "hazard", "FBLR"); m.box(0, 0.42, 0.1, 0.1, 0.1, 0.75, "hazard", "FBLR"); m.box(0, 0, 0.8, 0.1, 0.94, 0.1, "hazard", "FBLRTD")
    return m


def column():
    m = Mesh(); h = CLEAR + 0.02
    if near():
        m.rprism(0, 0, 0.13, 0.44, 0.44, 1.05, 0.08, 2, "dark", "dark"); m.rprism(0, 0, 1.18, 0.36, 0.36, h - 1.18, 0.07, 2, "clad")
        m.rprism(0, 0, 1.18, 0.40, 0.40, 0.05, 0.08, 2, "gold", "gold"); m.rprism(0, 0, h - 0.10, 0.62, 0.62, 0.08, 0.08, 2, "grey")
    elif not far():
        m.box(0, 0, 0.13, 0.42, 0.42, 1.05, "dark"); m.box(0, 0, 1.18, 0.36, 0.36, h - 1.18, "clad", "FBLR")
    else:
        m.box(0, 0, 0, 0.36, 0.36, h, "clad", "FBLR")
    return m


def column_signs():
    """Pictograms, extinguisher and the notice on a column."""
    m = Mesh()
    for a in (0, 180):
        q = Mesh(); y = -0.19
        for i, k in enumerate(("nosmoke", "noflame", "nophone")):
            q.quad((-0.14, y, 2.32 - i * 0.29), (0.14, y, 2.32 - i * 0.29), (0.14, y, 2.60 - i * 0.29), (-0.14, y, 2.60 - i * 0.29), k)
        m.add(q, ang=a)
    m.tube([(0.27, 0, 0.55), (0.27, 0, 0.98)], 0.07, 6, "hazard", cap=True)
    m.quad((0.226, -0.09, 1.0), (0.226, 0.09, 1.0), (0.226, 0.09, 1.17), (0.226, -0.09, 1.17), "extinguish")
    return m


def bin_():
    m = Mesh(); f = {k: "bin" for k in "FB"}
    if near():
        m.rprism(0, 0, 0, 0.46, 0.46, 0.86, 0.06, 1, "dark"); m.box(0, 0, 0.86, 0.50, 0.50, 0.07, "gold")
        for a in (0, 180):
            q = Mesh(); q.quad((-0.2, -0.232, 0.12), (0.2, -0.232, 0.12), (0.2, -0.232, 0.84), (-0.2, -0.232, 0.84), "bin"); m.add(q, ang=a)
    else:
        m.box(0, 0, 0, 0.48, 0.48, 0.93, "dark", "FBLRT", f)
    return m


def towels():
    """Paper towels above, bucket with a squeegee below."""
    m = Mesh()
    m.box(0, 0, 0, 0.07, 0.07, 0.75, "steel", "FBLR"); m.box(0, 0, 0.95, 0.34, 0.26, 0.44, "dark", "FBLRTD", {"F": "towel", "B": "towel"})
    m.box(0, 0, 0.55, 0.36, 0.28, 0.30, "grey", "FBLRD"); m.quad((-0.17, -0.13, 0.80), (0.17, -0.13, 0.80), (0.17, 0.13, 0.80), (-0.17, 0.13, 0.80), "blank")
    if near():
        m.tube([(0.08, 0.02, 0.68), (0.14, 0.0, 1.22)], 0.012, 4, "gold"); m.box(0.145, 0, 1.21, 0.03, 0.24, 0.05, "rubber", "FBLRTD")
    return m


def lamp_post():
    m = Mesh(); H = 6.6
    if near():
        m.tube([(0, 0, 0), (0, 0, 0.9)], 0.10, 8, "dark"); m.tube([(0, 0, 0.9), (0, 0, H - 0.1)], 0.065, 7, "grey", 0.045)
    else:
        m.box(0, 0, 0, 0.13, 0.13, H - 0.1, "grey", "FBLR")
    for s in (-1, 1):
        m.box(s * 0.42, 0, H - 0.14, 0.62, 0.28, 0.09, "dark", "FBLRTD", {"D": "led"} if not far() else None)
    m.box(0, 0, H - 0.16, 0.24, 0.10, 0.16, "grey")
    return m


def cctv():
    """Camera on a bracket, looks along -y. The origin is the wall behind it."""
    m = Mesh()
    m.box(0, -0.01, -0.07, 0.12, 0.02, 0.14, "grey", "FLRTD"); m.tube([(0, 0, 0), (0, -0.16, 0), (0, -0.20, 0.05)], 0.018, 4, "grey")
    m.box(0, -0.28, 0.05, 0.10, 0.32, 0.10, "clad", "FBLRTD", {"F": "blank"}); m.box(0, -0.30, 0.15, 0.13, 0.38, 0.012, "clad", "FBLRTD")
    return m


def cage(tex):
    """Steel cage of logs, or an ice chest, against the shop front."""
    m = Mesh(); w, d, h = 1.5, 0.7, 1.75
    if tex == "ice":
        m.box(0, 0, 0.08, w, d, h - 0.08, "clad", "FBLRT", {"F": "ice"}, {"F": (0, 0, 1, 1)})
        if near():
            m.box(0, 0, 0, w - 0.1, d - 0.1, 0.08, "rubber", "FLR"); m.box(0.66, -d / 2 - 0.015, 0.5, 0.03, 0.03, 0.8, "steel", "FLRTD")
            m.box(0, -d / 2 - 0.004, 1.62, w, 0.03, 0.03, "steel", "FTD")
        return m
    m.box(0, 0, 0.1, w - 0.06, d - 0.06, h - 0.15, "logs", "FBLRT")
    if near():
        for x in (-w / 2, w / 2):
            for y in (-d / 2, d / 2):
                m.box(x, y, 0, 0.05, 0.05, h, "steel", "FBLRT")
        for z in (0.08, h / 2, h - 0.05):
            for y in (-d / 2, d / 2):
                m.box(0, y, z, w, 0.03, 0.03, "steel", "FBTD")
    else:
        m.box(0, 0, h - 0.05, w + 0.05, d + 0.05, 0.05, "steel")
    return m


def air_unit():
    m = Mesh()
    m.box(0, 0, 0, 1.5, 0.9, 0.12, "kerb")
    if near():
        m.rprism(0, 0, 0.12, 0.62, 0.42, 1.45, 0.05, 1, "dark", "dark")
        for a in (0, 180):
            q = Mesh(); q.quad((-0.27, -0.212, 0.30), (0.27, -0.212, 0.30), (0.27, -0.212, 1.50), (-0.27, -0.212, 1.50), "airface"); m.add(q, ang=a)
        for s in (-1, 1):                   # coiled lines on hooks
            for k in range(2):
                P = [(s * (0.36 + 0.03 * k), 0.17 * math.cos(t), 0.95 + 0.20 * math.sin(t)) for t in [2 * math.pi * j / 9 for j in range(10)]]
                m.tube(P, 0.014, 4, "rubber")
        m.tube([(0.36, -0.1, 0.78), (0.5, -0.2, 0.2), (0.35, -0.35, 0.14), (0.1, -0.38, 0.14)], 0.012, 4, "rubber")
        for s in (-1, 1):
            m.add(bollard(), s * 0.66, -0.3)
    else:
        m.box(0, 0, 0.12, 0.62, 0.42, 1.45, "dark", "FBLRT", {"F": "airface", "B": "airface"})
    return m


def price_sign():
    """The tall sign by the road. Digits are separate: slots go to the layout file. Read from both ends of the road (faces x)."""
    m = Mesh(); W, D, H = 1.9, 0.34, 5.9
    if near():
        m.rprism(0, 0, 0, D + 0.25, W + 0.3, 0.22, 0.05, 1, "kerb", "kerb")
        m.rprism(0, 0, 0.22, D - 0.06, W - 0.06, H - 0.27, 0.06, 2, "dark"); m.rprism(0, 0, H - 0.05, D, W, 0.05, 0.06, 2, "gold", "gold")
        for z in (4.86, 4.05, 3.24, 2.43, 1.62):
            for s in (-1, 1):
                m.box(s * (D / 2 - 0.01), 0, z - 0.02, 0.03, W - 0.18, 0.035, "gold", "LRTD")
    else:
        m.box(0, 0, 0, D + 0.25, W + 0.3, 0.22, "kerb"); m.box(0, 0, 0.22, D - 0.06, W - 0.06, H - 0.27, "dark")
        m.box(0, 0, H - 0.05, D, W, 0.05, "gold")
    slots = []
    for a in (90, -90):
        q = Mesh(); y = -(D / 2 - 0.03) - 0.004; w = W / 2 - 0.09
        q.quad((-w, y, 4.93), (w, y, 4.93), (w, y, 5.80), (-w, y, 5.80), "b_head")
        for r in range(4):
            z = 4.10 - r * 0.81
            q.quad((-w, y, z + 0.50), (w, y, z + 0.50), (w, y, z + 0.72), (-w, y, z + 0.72), "lab%d" % (0, 1, 2, 3)[r], (0, 0.06, 1, 0.94))
            q.quad((-w, y, z), (w, y, z), (w, y, z + 0.49), (-w, y, z + 0.49), "blank")
            for k in range(4):              # three large, the tenth small and raised
                dw, dh = (0.36, 0.47) if k < 3 else (0.22, 0.29)
                cx = -0.60 + k * 0.38 if k < 3 else 0.55
                cz = z + 0.245 if k < 3 else z + 0.325
                slots.append((a, r, k, cx, y - 0.003, cz, dw, dh))
        if not far():
            for i, k in enumerate(("nosmoke", "engine", "cctv")):
                q.quad((-0.62 + i * 0.44, y, 0.62), (-0.26 + i * 0.44, y, 0.62), (-0.26 + i * 0.44, y, 0.98), (-0.62 + i * 0.44, y, 0.98), k)
            if a > 0:                       # the arrow points into the station on both faces
                q.quad((-0.7, y, 1.08), (0.7, y, 1.08), (0.7, y, 1.43), (-0.7, y, 1.43), "wayin")
            else:
                q.quad((-0.7, y, 1.08), (-0.3, y, 1.08), (-0.3, y, 1.43), (-0.7, y, 1.43), "wayin", (1, 0, 0.715, 1)); q.quad((-0.3, y, 1.08), (0.7, y, 1.08), (0.7, y, 1.43), (-0.3, y, 1.43), "wayin", (0, 0, 0.714, 1))
        m.add(q, ang=a)
    return m, slots


# ================================================================================================= canopy
def deck(lights=True, bay=(5.0, 8.0)):
    """5 x 8 m of roof: soffit panels, downlights, roofing."""
    m = Mesh(); w, d = bay; z = CLEAR
    n = 3 if not far() else 1
    for i in range(n):
        y0, y1 = -d / 2 + d * i / n, -d / 2 + d * (i + 1) / n
        m.quad((-w / 2, y1, z), (w / 2, y1, z), (w / 2, y0, z), (-w / 2, y0, z), "under")
    m.quad((-w / 2, -d / 2, z + 0.62), (w / 2, -d / 2, z + 0.62), (w / 2, d / 2, z + 0.62), (-w / 2, d / 2, z + 0.62), "roof")
    if lights:
        for y in (-2.2, 2.2):
            if near():
                m.box(0, y, z - 0.05, 0.92, 0.92, 0.05, "grey", "FBLR"); q = 0.46
                m.quad((-q, y + q, z - 0.05), (q, y + q, z - 0.05), (q, y - q, z - 0.05), (-q, y - q, z - 0.05), "grey")
                q = 0.38; m.quad((-q, y + q, z - 0.055), (q, y + q, z - 0.055), (q, y - q, z - 0.055), (-q, y - q, z - 0.055), "led")
            else:
                q = 0.42; m.quad((-q, y + q, z - 0.02), (q, y + q, z - 0.02), (q, y - q, z - 0.02), (-q, y - q, z - 0.02), "led")
    return m


PROFILE = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0)]          # soffit, face; r = rim


def fascia(l, off=0.0):
    """A straight length of lit edge, seen from -y; its inner edge lies on y = 0."""
    m = Mesh(); z0, z1 = CLEAR - 0.06, CLEAR - 0.06 + FASCIA; h = l / 2
    m.quad((-h, -RIM, z0), (h, -RIM, z0), (h, -RIM, z1), (-h, -RIM, z1), "fascia", off=off)
    if not far():
        m.quad((-h, 0, CLEAR), (h, 0, CLEAR), (h, -RIM, z0), (-h, -RIM, z0), "clad", off=off)
        m.quad((-h, -RIM, z1), (h, -RIM, z1), (h, -RIM + 0.18, z1), (-h, -RIM + 0.18, z1), "dark", off=off)
        m.quad((h, -RIM + 0.18, CLEAR + 0.6), (-h, -RIM + 0.18, CLEAR + 0.6), (-h, -RIM + 0.18, z1), (h, -RIM + 0.18, z1), "grey", off=off)
        m.quad((-h, -RIM + 0.18, CLEAR + 0.62), (h, -RIM + 0.18, CLEAR + 0.62), (h, 0, CLEAR + 0.62), (-h, 0, CLEAR + 0.62), "grey", off=off)
    return m


def fascia_corner():
    """Rounded corner; joins a length along -y (ending at x = 0) to one along +x."""
    m = Mesh(); z0, z1 = CLEAR - 0.06, CLEAR - 0.06 + FASCIA; n = 6 if near() else 2 if not far() else 1; u = 0
    P = [(RIM * math.sin(math.pi / 2 * i / n), -RIM * math.cos(math.pi / 2 * i / n)) for i in range(n + 1)]
    for p, q in zip(P, P[1:]):
        d = math.dist(p, q); np_, nq = (p[0] / RIM, p[1] / RIM, 0), (q[0] / RIM, q[1] / RIM, 0)
        m.face(((*p, z0), (*q, z0), (*q, z1), (*p, z1)), uvs("fascia", (0, 0, 1, 1), d, u), 0, [np_, nq, nq, np_]); u += d
        if not far():
            m.face(((0, 0, CLEAR), (*q, z0), (*p, z0)), uvs("clad", (0, 0, 1, 1), d)[:3], 0)
            m.face(((*p, z1), (*q, z1), (0, 0, z1)), uvs("dark", (0, 0, 1, 1), d)[:3], 0)
    return m


def brand_panel(w=3.6):
    """The firm's name in a lit box, hangs on the fascia (back at y = 0)."""
    m = Mesh(); h = w / 4
    if far():
        m.quad((-w / 2, -0.10, 0), (w / 2, -0.10, 0), (w / 2, -0.10, h), (-w / 2, -0.10, h), "b_word"); return m
    m.box(0, -0.05, 0, w, 0.10, h, "gold", "LRTD"); m.quad((-w / 2, -0.10, 0), (w / 2, -0.10, 0), (w / 2, -0.10, h), (-w / 2, -0.10, h), "b_word")
    return m


def canopy(nx, ny):
    m = Mesh(); W, D = nx * 5.0, ny * 8.0
    dk = deck()
    if far():
        m.quad((-W / 2, D / 2, CLEAR), (W / 2, D / 2, CLEAR), (W / 2, -D / 2, CLEAR), (-W / 2, -D / 2, CLEAR), "under")
        m.quad((-W / 2 - .4, -D / 2 - .4, CLEAR + 0.9), (W / 2 + .4, -D / 2 - .4, CLEAR + 0.9), (W / 2 + .4, D / 2 + .4, CLEAR + 0.9), (-W / 2 - .4, D / 2 + .4, CLEAR + 0.9), "roof")
        for i in range(nx):
            for j in range(ny * 2):
                x, y, q, z = -W / 2 + 2.5 + 5 * i, -D / 2 + 1.8 + 4.13 * j, 0.42, CLEAR - 0.02
                m.quad((x - q, y + q, z), (x + q, y + q, z), (x + q, y - q, z), (x - q, y - q, z), "led")
        for a, l, d in ((0, W, D), (90, D, W), (180, W, D), (270, D, W)):
            c, s = math.cos(math.radians(a - 90)), math.sin(math.radians(a - 90))
            m.add(fascia(l), c * d / 2, s * d / 2, 0, a)
    else:
        for i in range(nx):
            for j in range(ny):
                m.add(dk, -W / 2 + 2.5 + 5 * i, -D / 2 + 4 + 8 * j)
        for i in range(nx):
            m.add(fascia(5, 5.0 * i), -W / 2 + 2.5 + 5 * i, -D / 2); m.add(fascia(5, 5.0 * i), W / 2 - 2.5 - 5 * i, D / 2, 0, 180)
        for j in range(ny):
            m.add(fascia(8, 8.0 * j), W / 2, -D / 2 + 4 + 8 * j, 0, 90); m.add(fascia(8, 8.0 * j), -W / 2, D / 2 - 4 - 8 * j, 0, 270)
    for x, y, a in ((W / 2, -D / 2, 0), (W / 2, D / 2, 90), (-W / 2, D / 2, 180), (-W / 2, -D / 2, 270)):
        m.add(fascia_corner(), x, y, 0, a)
    z = CLEAR + 0.08
    b = brand_panel()
    m.add(b, -W / 2 + 2.8 if nx > 3 else 0, -D / 2 - RIM, z); m.add(b, W / 2 + RIM, 0, z, 90); m.add(b, -W / 2 - RIM, 0, z, 270)
    if nx > 5:
        m.add(b, W / 2 - 2.8, -D / 2 - RIM, z)
    if near():
        for x, y, a in ((-W / 2 + 0.2, -D / 2 + 0.2, 40), (W / 2 - 0.2, -D / 2 + 0.2, -40)):
            m.add(cctv(), x, y, CLEAR - 0.22, a); m.box(x, y, CLEAR - 0.3, 0.05, 0.05, 0.3, "grey", "FBLR")
    return m


# ================================================================================================= shop
SH, SF = 3.9, 0.95       # height of the parapet, height of the band above the glass


def shop(n, d, door):
    """n bays of 3 m, d deep; front at y = 0, facing -y; door is the bay of the sliding doors."""
    m = Mesh(); W = n * 3.0; x0 = -W / 2; g = SH - SF; roof = SH - 0.35
    bx = lambda i: x0 + 1.5 + 3 * i
    # walls outside
    for i in range(n):
        m.quad((bx(i) + 1.5, d, 0), (bx(i) - 1.5, d, 0), (bx(i) - 1.5, d, SH), (bx(i) + 1.5, d, SH), "wall") if not far() else None
    ns = max(1, round(d / 3.0)); dw = d / ns
    for j in range(ns if not far() else 1):
        a, b = (dw * j, dw * (j + 1)) if not far() else (0, d)
        m.quad((x0, b, 0), (x0, a, 0), (x0, a, SH), (x0, b, SH), "wall"); m.quad((-x0, a, 0), (-x0, b, 0), (-x0, b, SH), (-x0, a, SH), "wall")
    if far():
        m.quad((-x0, d, 0), (x0, d, 0), (x0, d, SH), (-x0, d, SH), "wall")
        for i in range(n):
            m.quad((bx(i) - 1.5, 0, 0), (bx(i) + 1.5, 0, 0), (bx(i) + 1.5, 0, g), (bx(i) - 1.5, 0, g), "front")
        m.box(0, d / 2 - 0.06, g, W + 0.12, d + 0.12, SF, "fascia", "FT", {"T": "roof"}); m.box(0, 0.32, 0, W + 0.12, 0.88, 0.02, "kerb", "F")
    else:
        # band round front and sides, parapet, roof
        m.box(0, 0.32, g, W + 0.12, 0.88, SF, "fascia", "FLRTBD", {"T": "dark", "B": "grey", "D": "grey"})
        m.quad((x0, 0, roof), (-x0, 0, roof), (-x0, d, roof), (x0, d, roof), "roof", (0, 0, 1, 1))
        for p, q in (((-x0, 0.7), (-x0, d)), ((-x0, d), (x0, d)), ((x0, d), (x0, 0.7))):
            k = (p[1] - q[1], q[0] - p[0]); l = math.hypot(*k); i = (k[0] / l * 0.18, k[1] / l * 0.18)
            a, b, c, e = (*p, SH), (*q, SH), (q[0] + i[0], q[1] + i[1], SH), (p[0] + i[0], p[1] + i[1], SH)
            m.quad(a, b, c, e, "dark"); m.quad((b[0] + i[0], b[1] + i[1], roof), (a[0] + i[0], a[1] + i[1], roof), e, c, "grey")
    m.add(brand_panel(3.2), bx(door), -0.12, g + 0.07)
    if n > 3:
        sx = bx(n - 1 if door < n / 2 else 0)
        if not far():
            m.box(sx, -0.16, g + 0.14, 2.6, 0.08, 0.65, "gold", "LRTD")
        m.quad((sx - 1.3, -0.20, g + 0.14), (sx + 1.3, -0.20, g + 0.14), (sx + 1.3, -0.20, g + 0.79), (sx - 1.3, -0.20, g + 0.79), "shop")
    if LOD == 1:
        for i in range(n):
            m.quad((bx(i) - 1.5, 0.02, 0), (bx(i) + 1.5, 0.02, 0), (bx(i) + 1.5, 0.02, g), (bx(i) - 1.5, 0.02, g), "front")
            m.box(bx(i) - 1.5 + (0.05 if i == 0 else 0), 0.0, 0, 0.09, 0.12, g, "dark", "FLR")
        m.box(-x0 - 0.05, 0.0, 0, 0.09, 0.12, g, "dark", "FLR")
        m.quad((bx(door) - 1.0, -0.02, 0), (bx(door) + 1.0, -0.02, 0), (bx(door) + 1.0, -0.02, 2.3), (bx(door) - 1.0, -0.02, 2.3), "front", (0.05, 0.12, 0.95, 0.8))
        m.box(x0 + W * 0.3, d * 0.6, roof, 1.3, 0.9, 0.95, "grey")
        return m
    if far():
        m.box(x0 + W * 0.3, d * 0.6, roof, 1.3, 0.9, 0.95, "grey"); return m
    # ---- shop front: frames, glass, plinth, sliding doors
    for i in range(n + 1):
        x = x0 + 3 * i + (0.06 if i == 0 else -0.06 if i == n else 0)
        m.box(x, 0.0, 0, 0.12, 0.14, g, "dark", "FBLR")
    for i in range(n):
        c = bx(i)
        if i == door:
            m.box(c, 0.0, 2.32, 2.88, 0.14, 0.08, "dark", "FBTD"); G(m, c - 1.44, c + 1.44, 0.0, 2.40, g)
            for s, o in ((-1, -0.03), (1, 0.03)):
                for xx in (0.03, 0.96):
                    m.box(c + s * xx, o, 0.02, 0.06, 0.05, 2.30, "steel", "FBLR")
                m.box(c + s * 0.5, o, 0.02, 0.9, 0.05, 0.12, "steel", "FBT"); G(m, c + min(0, s), c + max(0, s), o, 0.14, 2.3)
                G(m, c + s * 1.22 - 0.22, c + s * 1.22 + 0.22, 0, 0.1, 2.32)
            m.quad((c + 0.32, -0.02, 1.35), (c + 0.72, -0.02, 1.35), (c + 0.72, -0.02, 1.65), (c + 0.32, -0.02, 1.65), "hours")
            m.box(c, -0.75, 0.0, 1.9, 1.1, 0.015, "rubber", "T")
            continue
        m.box(c, 0.0, 0, 2.88, 0.16, 0.42, "dark", "FBT"); m.box(c, 0.0, 2.25, 2.88, 0.10, 0.06, "dark", "FBTD"); m.box(c, 0.0, 0.42, 0.06, 0.10, g - 0.42, "dark", "FBLR")
        G(m, c - 1.44, c + 1.44, 0.0, 0.42, g)
        if i % 2 == (door + 1) % 2:
            for s, k in ((-0.72, "poster1"), (0.72, "poster2")):
                m.quad((c + s - 0.36, -0.012, 0.75), (c + s + 0.36, -0.012, 0.75), (c + s + 0.36, -0.012, 1.83), (c + s - 0.36, -0.012, 1.83), k)
    # ---- inside
    e = 0.12
    m.quad((x0, 0, 0.012), (-x0, 0, 0.012), (-x0, d - e, 0.012), (x0, d - e, 0.012), "tile") if False else None
    nx, nd = n * 2, max(2, round(d / 1.5))
    for i in range(nx):
        for j in range(nd):
            a, b, c, f = x0 + W * i / nx, x0 + W * (i + 1) / nx, (d - e) * j / nd, (d - e) * (j + 1) / nd
            m.quad((a, c, 0.012), (b, c, 0.012), (b, f, 0.012), (a, f, 0.012), "tile"); m.quad((a, f, g), (b, f, g), (b, c, g), (a, c, g), "ceil")
    for i in range(n):                    # back wall: fridges, then shelves
        k = "fridge" if i < max(2, n // 2) else "prod2"
        m.quad((bx(i) - 1.5, d - 0.7, 0), (bx(i) + 1.5, d - 0.7, 0), (bx(i) + 1.5, d - 0.7, 2.1), (bx(i) - 1.5, d - 0.7, 2.1), k)
        m.quad((bx(i) - 1.5, d - e, 2.1), (bx(i) + 1.5, d - e, 2.1), (bx(i) + 1.5, d - e, g), (bx(i) - 1.5, d - e, g), "clad")
        m.quad((bx(i) - 1.5, d - 0.7, 2.1), (bx(i) + 1.5, d - 0.7, 2.1), (bx(i) + 1.5, d - e, 2.1), (bx(i) - 1.5, d - e, 2.1), "dark")
    for s in (-1, 1):                     # side walls
        X = s * (W / 2 - e)
        a, b = ((X, 0.1, 0), (X, d - 0.1, 0)) if s < 0 else ((X, d - 0.1, 0), (X, 0.1, 0))
        m.quad(a, b, (b[0], b[1], g), (a[0], a[1], g), "clad", (0, 0.2, 1, 0.8))
    # till counter by the end wall next to the door, gantry behind it
    s = -1 if door < n / 2 else 1
    X = s * (W / 2 - 0.35); ln = min(4.2, d - 2.6); yc = 1.0 + ln / 2
    q = Mesh(); q.quad((-ln / 2, 0, 0.0), (ln / 2, 0, 0.0), (ln / 2, 0, 2.6), (-ln / 2, 0, 2.6), "backbar"); m.add(q, X, yc, 0, 90 if s < 0 else -90)
    cx = s * (W / 2 - 1.75)
    m.box(cx, yc, 0, 0.7, ln, 0.95, "dark", "FBLRT", {"T": "grey", "L" if s > 0 else "R": "prod1"}, {"L" if s > 0 else "R": (0, 0, 0.8, 0.6)})
    for y in (yc - ln * 0.25, yc + ln * 0.2):
        m.box(cx, y, 0.95, 0.08, 0.08, 0.2, "rubber", "FBLR"); m.box(cx, y, 1.12, 0.06, 0.40, 0.32, "rubber", "FBLRTD", {"R" if s < 0 else "L": "till", "L" if s < 0 else "R": "till"})
        m.box(cx + s * -0.2, y + 0.35, 0.95, 0.12, 0.18, 0.08, "rubber")
    # gondolas, end on to the glass
    rows = [x0 + 3 * i for i in range(1, n) if abs(x0 + 3 * i - bx(door)) > 0.5 and abs(x0 + 3 * i - cx) > 1.6]
    for i, x in enumerate(rows):
        y0, y1 = 1.6, d - 2.0; L = y1 - y0; y = (y0 + y1) / 2
        m.box(x, y, 0, 0.44, L, 0.14, "dark", "FBLR"); m.box(x, y, 0.14, 0.40, L, 1.36, "prod1", "FBLRT", {"T": "grey", "R": "prod2" if i % 2 else "prod1", "F": "poster1" if i % 2 else "prod2"}, {"F": (0, 0, 1, 1) if i % 2 else (0, 0, 0.25, 1)})
        for k in range(5):
            z = 0.14 + 1.36 * (k / 5.12 + 0.002)
            for t in (-1, 1):
                m.box(x + t * 0.255, y, z, 0.11, L, 0.028, "steel", "FBTD" + ("R" if t > 0 else "L"))
    # ---- outside: roof plant, back door, vents, cameras, notices, door mat light
    m.box(x0 + W * 0.3, d * 0.6, roof, 1.3, 0.9, 0.95, "grey", "FBLRT"); m.box(x0 + W * 0.3, d * 0.6 - 0.455, roof + 0.15, 1.0, 0.02, 0.6, "blank", "F")
    for i in range(6):
        m.box(x0 + W * 0.3, d * 0.6 - 0.48, roof + 0.18 + i * 0.1, 1.0, 0.04, 0.03, "steel", "FTD")
    m.box(-x0 - W * 0.25, d * 0.7, roof, 0.8, 0.8, 0.6, "steel"); m.tube([(0, d * 0.75, roof), (0, d * 0.75, roof + 0.6)], 0.12, 8, "steel", cap=True)
    m.box(-x0 - 1.4, d + 0.02, 0, 1.0, 0.06, 2.1, "dark", "BLRT"); m.box(-x0 - 3.4, d + 0.02, 2.3, 0.9, 0.05, 0.5, "steel", "BLRTD")
    for s in (-1, 1):
        m.add(cctv(), s * (W / 2 - 0.4), -0.12, g - 0.05)
        q = Mesh(); q.quad((-0.55, 0, 2.2), (0.55, 0, 2.2), (0.55, 0, 2.48), (-0.55, 0, 2.48), "notice"); m.add(q, s * (W / 2 + 0.015), d * 0.35, 0, 90 * s)
        m.box(s * (W / 2 + 0.04), d * 0.7, 0.0, 0.08, 0.10, SH - 0.3, "grey", "FBLR")
    return m


def G(m, x0, x1, y, z0, z1):
    """A pane, seen from both sides through one face."""
    m.face(((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)), [(x0 / 3, z0 / 3), (x1 / 3, z0 / 3), (x1 / 3, z1 / 3), (x0 / 3, z1 / 3)], 2)


# ================================================================================================= car wash
def car_wash():
    """Roll-over wash, 5 x 10 m, cars enter from -y. Centre at the origin."""
    m = Mesh(); W, D, H = 5.0, 10.0, 4.2
    for s in (-1, 1):
        for j in range(3):
            a, b = -D / 2 + D * j / 3, -D / 2 + D * (j + 1) / 3
            if far() and j:
                continue
            if far():
                b = D / 2
            X = s * W / 2
            p, q = ((X, b, 0), (X, a, 0)) if s < 0 else ((X, a, 0), (X, b, 0))
            m.quad(p, q, (q[0], q[1], H), (p[0], p[1], H), "wall")
            if not far():
                X -= s * 0.2; p, q = (X, a, 0), (X, b, 0)
                if s > 0: p, q = q, p
                m.quad(p, q, (q[0], q[1], H - 0.9), (p[0], p[1], H - 0.9), "clad", (0, 0.1, 1, 0.9))
        for a in (0, 180):
            q = Mesh(); q.box(s * (W / 2 - 0.1), -D / 2 - 0.0, 0, 0.2, 0.02, H - 0.9, "hazard", "F"); m.add(q, ang=a)
    m.box(0, 0, H - 0.9, W + 0.1, D + 0.1, 0.95, "fascia", "FBLRTD", {"T": "roof", "D": "under"})
    for a in (0, 180):
        q = Mesh(); q.quad((-0.95, -D / 2 - 0.07, H - 0.88), (0.95, -D / 2 - 0.07, H - 0.88), (0.95, -D / 2 - 0.07, H + 0.9), (-0.95, -D / 2 - 0.07, H + 0.9), "washface")
        if not far():
            q.box(0, -D / 2 + 0.03, H + 0.04, 1.96, 0.18, 0.88, "gold", "LRT")
        m.add(q, ang=a)
    if far():
        m.quad((-W / 2, 0, 0), (W / 2, 0, 0), (W / 2, 0, H - 0.9), (-W / 2, 0, H - 0.9), "blank"); m.quad((W / 2, 0, 0), (-W / 2, 0, 0), (-W / 2, 0, H - 0.9), (W / 2, 0, H - 0.9), "blank"); return m
    # the machine: gantry with two upright brushes and one across
    y = 1.2
    for s in (-1, 1):
        m.box(s * 2.02, y, 0.05, 0.4, 1.3, 3.0, "gold", "FBLR", {"F": "dark", "B": "dark"}); m.box(s * 2.02, y, 0.05, 0.12, 9.0, 0.06, "steel", "LRT")
        m.tube([(s * 1.45, y - 0.2, 0.25), (s * 1.45, y - 0.2, 2.7)], 0.42, 12 if near() else 6, "clad")
        fix_brush(m, 12 if near() else 6)
    m.box(0, y, 2.6, 4.0, 1.2, 0.6, "dark", "FBTD"); m.tube([(-1.7, y + 0.5, 2.35), (1.7, y + 0.5, 2.35)], 0.36, 12 if near() else 6, "clad"); fix_brush(m, 12 if near() else 6)
    if near():
        for x in (-1.2, 0, 1.2):
            m.box(x, 0, H - 0.93, 0.5, 6.0, 0.04, "led", "FBLRD")
        m.decal(0, 0, 0.6, 7.5, "drain"); m.box(-W / 2 - 0.55, -D / 2 - 0.2, 0, 0.36, 0.26, 1.35, "dark", "FBLRT", {"F": "pumpF"}, {"F": (0.70, 0.695, 0.965, 0.985)}); m.add(bollard(), -W / 2 - 0.35, -D / 2 - 0.7); m.add(bollard(), W / 2 + 0.05, -D / 2 - 0.7)
    return m


def fix_brush(m, n):
    """The pipe just made becomes bristles."""
    for i in range(n):
        p, uv, k, mt = m.f[-1 - i]
        a = uvs("brush", (i / n, 0, (i + 1) / n, 1)); lo = min(range(4), key=lambda j: (p[j][2], p[j][0]))
        m.f[-1 - i] = (p, [a[(j - lo) % 4] for j in range(4)], k, mt)


# ================================================================================================= stations
SIZES = {
    # canopy decks, islands (x, y, pumps on it, turned), shop bays, depth, door, front of the shop, its x; apron cells of 4 m
    "S": dict(nx=3, ny=1, isl=[(-3.75, 0, 1, 0), (3.75, 0, 1, 180)], bays=4, depth=7.0, door=1, sy=8.0, sx=0.0, apron=(-14, -12, 14, 16), sign=(-11.5, -10.6), wash=None),
    "M": dict(nx=4, ny=2, isl=[(-5, -4, 2, 0), (5, -4, 2, 0), (-5, 4, 2, 0), (5, 4, 2, 0)], bays=6, depth=9.0, door=2, sy=13.0, sx=0.0, apron=(-20, -16, 20, 24), sign=(-17.0, -14.4), wash=None),
    "L": dict(nx=6, ny=2, isl=[(-10, -4, 2, 0), (0, -4, 2, 0), (10, -4, 2, 0), (-10, 4, 2, 0), (0, 4, 2, 0), (10, 4, 2, 0)], bays=8, depth=10.0, door=3, sy=13.0, sx=-4.0,
              apron=(-24, -16, 28, 24), sign=(-20.5, -14.4), wash=(23.0, 8.0)),
}


def pumps_of(sz):
    out, n = [], 0
    for x, y, k, t in SIZES[sz]["isl"]:
        for px in ((-2.3, 2.3) if k == 2 else ((-0.8,) if t == 0 else (0.8,))):
            n += 1; out.append((x + px, y, 0.15, n))
    return out


def floor(sz):
    """The apron: concrete bays by the pumps, asphalt round them, kerbs, marks, drains, stains."""
    import random
    R = random.Random(sz); m = Mesh(); k = SIZES[sz]; x0, y0, x1, y1 = k["apron"]; W, D = k["nx"] * 2.5, k["ny"] * 4.0; z = 0.004
    if far():
        cw, cd = W + 1, D
        nx, ny = round((x1 - x0) / 7), round((y1 - y0) / 7); px, py = (x1 - x0) / nx, (y1 - y0) / ny
        for i in range(nx):
            for j in range(ny):
                a, b = x0 + px * i, y0 + py * j; m.quad((a, b, 0), (a + px, b, 0), (a + px, b + py, 0), (a, b + py, 0), "asph", turn=(i + j) % 4)
        m.quad((-cw, -cd, z), (cw, -cd, z), (cw, cd, z), (-cw, cd, z), "conc1", (0.1, 0.1, 0.9, 0.9)); return m
    for i in range((x1 - x0) // 4):
        for j in range((y1 - y0) // 4):
            x, y = x0 + 4 * i, y0 + 4 * j
            c = abs(x + 2) < W + 1.5 and abs(y + 2) < D + 0.5
            m.quad((x, y, z), (x + 4, y, z), (x + 4, y + 4, z), (x, y + 4, z), ("conc2" if R.random() < 0.3 else "conc1") if c else "asph", turn=R.randrange(4))
    # kerb: back and sides
    for cx, cy, w, d in ((x0 + 0.075, (y0 + y1) / 2 + 2, 0.15, y1 - y0 - 4), (x1 - 0.075, (y0 + y1) / 2 + 2, 0.15, y1 - y0 - 4), ((x0 + x1) / 2, y1 - 0.075, x1 - x0, 0.15)):
        m.box(cx, cy, 0, w, d, 0.13, "kerb")
    fx0, fx1 = x0 + 8, x1 - 8                 # strip between way in and way out
    m.rprism((fx0 + fx1) / 2, y0 + 0.9, 0, fx1 - fx0, 1.2, 0.13, 0.5, 4, "kerb")
    yc, a, b = y0 + 0.9, fx0 + 0.6, fx1 - 0.6
    n = max(1, round((b - a) / 4)); st = (b - a) / n
    for i in range(n):
        m.quad((a + st * i, yc - 0.6, 0.13), (a + st * i + st, yc - 0.6, 0.13), (a + st * i + st, yc + 0.6, 0.13), (a + st * i, yc + 0.6, 0.13), "asph", (0, 0.1, 1, 0.4))
    end = [p for p, _ in m.ring(1.2, 1.2, 0.5, 4)]; uv = uvs("asph"); s0 = (uv[1][0] - uv[0][0]) / 4
    for x, s in ((a, -1), (b, 1)):
        q = [(x + p[0], yc + p[1], 0.13) for p in end if p[0] * s > 0] + [(x, yc - s * -0.6, 0.13), (x, yc - s * 0.6, 0.13)]
        m.face(q, [(uv[0][0] + (p[0] - x + 1) * s0, uv[0][1] + (p[1] - yc + 1) * s0) for p in q], 0, [(0, 0, 1)] * len(q))
    sx, sy = k["sign"]; m.rprism(sx, sy, 0, 2.6, 2.6, 0.13, 0.5, 4, "kerb", "conc1", topf=(0.05, 0.05, 0.6, 0.6))
    d = m.decal
    ys = sorted({i[1] for i in k["isl"]}); lanes = [ys[0] - 2.35, ys[-1] + 2.35] + ([ys[0] + 2.35, ys[1] - 2.35] if len(ys) > 1 else [])
    for i, y in enumerate(lanes):
        l = min(k["nx"] * 5.0, 14.0); reps = max(1, round(k["nx"] * 5 / 12))
        for r in range(reps):
            d(-k["nx"] * 2.5 + (r + 0.5) * k["nx"] * 5 / reps, y, l, 3.0, "lane", 0 if i % 2 else 180, 0.008)
    for px, py, _, n in pumps_of(sz):         # drips where cars stand
        for s in (-1, 1):
            d(px + R.uniform(-0.6, 0.6), py + s * R.uniform(1.0, 1.7), R.uniform(0.9, 1.9), R.uniform(0.8, 1.4), R.choice(("oil1", "oil2", "oil2", "oil3")), R.uniform(0, 360), 0.012)
    for _ in range({"S": 5, "M": 10, "L": 14}[sz]):
        d(R.uniform(x0 + 3, x1 - 3), R.uniform(y0 + 3, k["sy"] - 2), R.uniform(0.8, 2.2), R.uniform(0.8, 2.0), R.choice(("oil1", "oil2")), R.uniform(0, 360), 0.012)
    for _ in range(4):
        d(R.uniform(x0 + 5, x1 - 5), R.uniform(y0 + 3, -D - 1.5), 7, 1.75, "tyre", R.uniform(-25, 25), 0.010)
    d(x1 - 6, y0 + 5, 2.0, 1.6, "patch", 8, 0.009)
    a = 0.016
    d(x0 + 6.0, y0 + 3.2, 0.9, 2.4, "arrow", 0, a); d(x1 - 5.0, y0 + 3.2, 0.9, 2.4, "arrow", 180, a)
    for y in ys:                              # painted lane lines beside the islands
        for s in (-1, 1):
            for x, _, kk, _ in [i for i in k["isl"] if i[1] == y]:
                d(x, y + s * 0.78, 7.6 if kk == 2 else 4.2, 0.10, "line", 0, a)
    d(k["sx"] + 1.5 * (2 * k["door"] + 1 - k["bays"]), k["sy"] - 1.75, 3.0, 2.4, "hatch", 0, a)         # keep clear at the door
    # parking bays at the shop end, away from the door
    for i in range({"S": 2, "M": 4, "L": 4}[sz]):
        x = k["sx"] + k["bays"] * 1.5 - 0.1 - i * 2.5
        d(x, k["sy"] - 2.6 - 0.9, 4.4, 0.10, "line", 90, a)
    # gullies across the ends of the canopy, tanker filler covers in their hatched box
    for s in (-1, 1):
        for y in ys:
            d(s * (W + 1.4), y + 2.0, 0.42, 1.3, "drain", 0, a, (0, 0, 0.5, 1)) if False else d(s * (W + 1.4), y, 1.5, 0.5, "drain", 90, a)
    tx = x0 + 2.4 if sz != "S" else x1 - 2.6; ty = 1.0
    d(tx, ty, 6.0, 1.7, "hatch", 90, a)
    for i in range({"S": 3, "M": 4, "L": 5}[sz]):
        d(tx, ty - 2.1 + i * 1.02, 0.72, 0.72, "cover1" if i % 2 == 0 else "cover2", 0, a + 0.004)
    return m


def station(sz):
    k = SIZES[sz]; m = Mesh(); W, D = k["nx"] * 2.5, k["ny"] * 4.0
    info = dict(boxes=[], digits=[], lamps=[])
    def solid(name, x, y, z, w, d, h): info["boxes"].append(dict(part=name, pos=[round(x, 3), round(z + h / 2, 3), round(-y, 3)], size=[round(w, 3), round(h, 3), round(d, 3)]))
    m.add(canopy(k["nx"], k["ny"])); solid("canopy", 0, 0, CLEAR - 0.06, 2 * W + 0.8, 2 * D + 0.8, FASCIA)
    for n, (x, y, c, t) in enumerate(k["isl"]):
        l = 8.0 if c == 2 else 4.6
        m.add(island(l), x, y); solid("island", x, y, 0, l, 1.3, 0.15)
        cx = x if c == 2 else x + (1.0 if t == 0 else -1.0)
        m.add(column(), cx, y); solid("column", cx, y, 0, 0.44, 0.44, CLEAR)
        for s in (-1, 1):
            hx = x + s * (l / 2 - 0.28)
            if not far():
                m.add(hoop(), hx, y);
            solid("guard", hx, y, 0.15, 0.12, 1.0, 0.72)
        if not far():
            m.add(bin_(), cx + 0.75, y, 0.15); m.add(towels(), cx - 0.65 if c == 2 else cx + 0.32 * 0 - (0.65 if t == 180 else -1.25), y, 0.15)
        if near():
            m.add(column_signs(), cx, y)
    fl = Mesh()
    for x, y, z, n in pumps_of(sz):
        solid("pump", x, y, z, 1.3, 0.62, 2.1)
        if not far():
            number(fl, x, y, z + 2.16, n)
    m.add(fl)
    m.add(shop(k["bays"], k["depth"], k["door"]), k["sx"], k["sy"])
    w = k["bays"] * 3.0; solid("shop", k["sx"], k["sy"] + k["depth"] / 2, 0, w, k["depth"], SH)
    door_x = k["sx"] + 1.5 * (2 * k["door"] + 1 - k["bays"])
    # goods outside: at the end of the front that is not the way in
    gx = k["sx"] + w / 2 - 0.9
    for i, t in enumerate(("logs", "ice")):
        x = gx - i * 1.7
        if not far():
            m.add(cage(t), x, k["sy"] - 0.55)
        solid(t, x, k["sy"] - 0.55, 0, 1.5, 0.7, 1.75)
    if not far():
        m.add(bin_(), door_x + 1.9, k["sy"] - 0.45)
        for i in range(4):
            m.add(bollard(), door_x - 1.8 + i * 1.2, k["sy"] - 3.15)
    for i in range(4):
        solid("bollard", door_x - 1.8 + i * 1.2, k["sy"] - 3.15, 0, 0.15, 0.15, 1.02)
    sg, sl = price_sign(); sx, sy = k["sign"]; m.add(sg, sx, sy); solid("sign", sx, sy, 0, 0.6, 2.2, 5.9)
    for a, r, i, cx, y, cz, dw, dh in sl:
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        info["digits"].append(dict(row=r, place=i, pos=[round(sx - y * q, 4), round(cz, 4), round(-(sy + cx * q), 4)], yaw=a, size=[dw, dh], side=0 if a > 0 else 1))
    x0, y0, x1, y1 = k["apron"]
    ax, ay = (x1 - 1.5, 2.0) if sz != "S" else (x0 + 1.5, 4.0)
    if sz == "L":
        ax, ay = 18.6, 2.0
    if not far():
        m.add(air_unit(), ax, ay, 0, 90 if sz == "S" else -90)
    solid("air", ax, ay, 0, 0.9, 1.5, 1.6)
    for x, y in ((x0 + 0.8, y1 - 1.0), (x1 - 0.8, y1 - 1.0), (x1 - 0.8, y0 + 5.0), (x0 + 0.8, y0 + 8.0)):
        m.add(lamp_post(), x, y); solid("lamp", x, y, 0, 0.2, 0.2, 6.6); info["lamps"].append(dict(kind="post", pos=[x, 6.3, -y], range=14))
    # over the lanes, never over an island: a lamp beside a column burns a white spot on it
    for x in ([-5.6, 5.6] if k["nx"] == 3 else [-W + 5 + 10 * i for i in range(k["nx"] // 2)]):
        for y in ([-2.4, 2.4] if k["ny"] == 1 else [-6.6, 0.0, 6.6]):
            info["lamps"].append(dict(kind="canopy", pos=[x, 4.2, -y], range=13))
    for i in ([0] if k["bays"] < 5 else [-1, 1]):
        info["lamps"].append(dict(kind="shop", pos=[k["sx"] + i * k["bays"] * 0.75, 2.5, -(k["sy"] + 2.2)], range=10))
    if k["wash"]:
        info["lamps"].append(dict(kind="shop", pos=[k["wash"][0], 2.9, -(k["wash"][1] - 3.0)], range=8))
    if k["wash"]:
        wx, wy = k["wash"]; m.add(car_wash(), wx, wy)
        for s in (-1, 1):
            solid("wash", wx + s * 2.35, wy, 0, 0.3, 10.0, 4.2)
        solid("wash", wx, wy, 3.3, 5.0, 10.0, 0.95)
    info["pumps"] = [[x, z, -y] for x, y, z, _ in pumps_of(sz)]
    info["apron"] = [x0, -y1, x1, -y0]; info["shop_door"] = [door_x, 0, -k["sy"]]
    return m, info


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for o in list(bpy.data.meshes):
        bpy.data.meshes.remove(o)


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_image_format="NONE", export_yup=True, export_apply=False, export_cameras=False, export_lights=False,
                              export_animations=False, export_tangents=False, export_extras=False)


def build(log):
    global LOD
    lay = dict(brand=BRAND, axes="Godot: x along the road, z towards the road, y up; metres; origin on the ground under the canopy centre",
               materials=list(MATS), sizes={}); bad = []
    clear()
    for lod in range(3):
        LOD = lod; pump().obj("pump_%s" % ("near", "mid", "far")[lod]).location = (-60, lod * 3, 0)
    for si, sz in enumerate(SIZES):
        e = lay["sizes"][sz] = {}; bb = []; tr = {}
        for lod in range(3):
            LOD = lod; nm = ("near", "mid", "far")[lod]
            m, info = station(sz); f = floor(sz); pp = pump()
            full = Mesh(); full.add(m); full.add(f)
            for x, y, z, _ in pumps_of(sz):
                full.add(pp, x, y, z)
            if lod == 0:
                e.update(info)
            if lod:                   # middle and far in one piece, pumps and floor included
                full.obj("%s_%s" % (sz, nm))
            else:
                m.obj(sz + "_near"); f.obj(sz + "_floor")
            tr[nm] = full.tris() + 2 * len(info["digits"])
            bb.append(full.bounds())
        e["triangles"] = tr; e["bounds"] = [round(v, 3) for v in bb[0]]
        diff = max(abs(a - b) for q in bb[1:] for a, b in zip(bb[0], q))
        log("%s triangles %s, largest difference of the boxes %.3f m, box %s" % (sz, tr, diff, e["bounds"]))
        if diff > 0.05: bad.append("%s boxes differ: %s" % (sz, [[round(v, 2) for v in q] for q in bb]))
        lim = {"S": (25000, 6000, 800), "M": (25000, 6000, 800), "L": (40000, 10000, 1200)}[sz]
        for a, b in zip(tr.values(), lim):
            if a > b: bad.append("%s has %d triangles, limit %d" % (sz, a, b))
    # digits: one small mesh each, unit size, centre at the origin, facing the road
    LOD = 0
    for i in range(10):
        q = Mesh(); q.quad((-0.5, 0, -0.5), (0.5, 0, -0.5), (0.5, 0, 0.5), (-0.5, 0, 0.5), "led%d" % i); q.obj("digit_%d" % i).location = (-70 + i, 0, 0)
    export(os.path.join(HERE, "fuel_station.glb"))
    json.dump(lay, open(os.path.join(HERE, "fuel_layout.json"), "w", newline="\n"), indent=1)
    if "--parts" in sys.argv or True:
        clear()
        for i, (nm, fn) in enumerate({"part_pump": pump, "part_island_1": lambda: island(4.6), "part_island_2": lambda: island(8.0), "part_column": column, "part_column_signs": column_signs, "part_bollard": bollard,
                                      "part_guard": hoop, "part_bin": bin_, "part_towels": towels, "part_lamp_post": lamp_post, "part_cctv": cctv, "part_logs": lambda: cage("logs"), "part_ice": lambda: cage("ice"),
                                      "part_air": air_unit, "part_price_sign": lambda: price_sign()[0], "part_canopy_deck_5x8": deck, "part_fascia_5": lambda: fascia(5), "part_fascia_8": lambda: fascia(8),
                                      "part_fascia_corner": fascia_corner, "part_brand_panel": brand_panel, "part_shop_4": lambda: shop(4, 7.0, 1), "part_shop_6": lambda: shop(6, 9.0, 2),
                                      "part_shop_8": lambda: shop(8, 10.0, 3), "part_car_wash": car_wash}.items()):
            q = fn(); q.obj(nm).location = (i * 12, 0, 0); log("%s %d" % (nm, q.tris()))
        export(os.path.join(HERE, "fuel_parts.glb"))
    for b in bad:
        log("WARNING " + b)


if __name__ == "__main__":
    ctypes.windll.kernel32.SetPriorityClass(ctypes.c_void_p(-1), 0x4000)
    A = sys.argv[sys.argv.index("--") + 1:]
    log = lambda s: open(A[0], "a", encoding="utf-8").write(s + "\n")
    try:
        t = time.time()
        if "notex" not in A:
            T.build(os.path.join(HERE, "textures"), BRAND)
        build(log); log("DONE %.0f s" % (time.time() - t))
    except Exception:
        log(traceback.format_exc() + "\nFAIL")
