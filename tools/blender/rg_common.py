# Medway Drive roof guns and arena props: shared mesh builder, .glb writer and preview renders
# (used by rg_build.py; the textures come from rg_tex.py).
#
# Coordinates are the GAME's: x across, y up, z forward (a car's nose is +z). The .glb is written directly, so
# there is no axis conversion and every node has an identity rotation.
#
# Every model shares one atlas (assets/textures/rg/rg_col, rg_orm, rg_nrm; cells in CELLS below) as the material
# "rg_atlas". Lamps are a second, plain glowing material "rg_glow_<colour>". Ambient occlusion is in the vertex
# colours, which Godot multiplies into the albedo.
import bpy, math, os, json, struct, random, time
from contextlib import contextmanager
import numpy as np
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")
PREVIEWS = os.path.join(HERE, "previews")
TEX = os.path.join(ROOT, "assets", "textures", "rg")

# atlas cells: name -> (column, row from the top, cells across); the grid is 4 x 4, "small" cells are 16 x 16
CELLS = {
    "steel": (0, 0), "gun": (1, 0), "rust": (2, 0), "primer": (3, 0),
    "grey": (0, 1), "yellow": (1, 1), "hazard": (2, 1), "tread": (3, 1),
    "rubber": (0, 2), "wood": (1, 2), "green": (2, 2), "blue": (3, 2),
    "brass": (0, 3), "heat": (1, 3), "label": (2, 3), "small": (3, 3),
}
SMALL = ["edge", "weld", "white", "black", "red", "chrome", "cream", "dark",
         "edge2", "weld2", "white2", "black2", "red2", "chrome2", "cream2", "dark2"]
LABELS = ["AMMO", "REPAIR", "N2O", "SORRY", "OOPS", "KEEP BACK"]
GLOW = {"amber": (1.0, 0.36, 0.01), "green": (0.02, 0.8, 0.08), "blue": (0.02, 0.22, 1.0), "red": (1.0, 0.03, 0.015)}

_LOG = [None]
_T0 = time.time()


def log_to(path):
    _LOG[0] = path
    open(path, "w").close()


def log(*a):
    s = "[%6.1fs] " % (time.time() - _T0) + " ".join(str(x) for x in a)
    print(s)
    if _LOG[0]:
        with open(_LOG[0], "a", encoding="utf-8", newline="\n") as f:
            f.write(s + "\n")


def V(*a):
    return Vector(a)


class Model:
    """Nodes in order; each has an origin (model space) and triangles per material."""

    def __init__(self, name, seed=1):
        self.name = name
        self.nodes = []          # [name, origin, parent index or -1, {mat: [tri]}]
        self.cur = None
        self.m = Matrix.Identity(4)
        self.rnd = random.Random(seed)
        self.span = 0.55         # metres of surface one atlas cell covers

    def node(self, name, origin=(0, 0, 0), parent=None):
        pi = -1 if parent is None else [n[0] for n in self.nodes].index(parent)
        self.nodes.append([name, Vector(origin), pi, {}])
        self.cur = self.nodes[-1]

    @contextmanager
    def at(self, pos=(0, 0, 0), rot=(0, 0, 0)):
        """Work in a frame moved to `pos` and turned by `rot` (degrees, x then y then z)."""
        old = self.m
        self.m = old @ Matrix.Translation(Vector(pos)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
        yield
        self.m = old

    @contextmanager
    def along(self, a, b):
        """A frame at `a` whose +z points to `b`; gives the length."""
        old = self.m
        d = Vector(b) - Vector(a)
        z = d.normalized()
        x = (Vector((0, 1, 0)) if abs(z.y) < 0.95 else Vector((0, 0, 1))).cross(z).normalized()
        y = z.cross(x)
        r = Matrix((x, y, z)).transposed().to_4x4()
        self.m = old @ Matrix.Translation(Vector(a)) @ r
        yield d.length
        self.m = old

    # ---- texture mapping
    def rect(self, cell, w, h, fit=False):
        """(a, b) in 0..1 of a w x h metre patch (b up) -> atlas uv (v down)."""
        inset = 0.03
        if cell.startswith("L:"):
            c, r = CELLS["label"]
            i = LABELS.index(cell[2:])
            n = len(LABELS)
            return lambda a, b: ((c + 0.01 + 0.98 * a) / 4.0, (r + (i + 0.04 + 0.92 * (1 - b)) / n) / 4.0)
        if cell in SMALL:
            c, r = CELLS["small"]
            i = SMALL.index(cell)
            c, r, n, inset = c * 4 + i % 4, r * 4 + i // 4, 16.0, 0.16
            fit = True
        else:
            c, r = CELLS[cell]
            n = 4.0
        k = 1.0 - 2 * inset
        su, sv = (1.0, 1.0) if fit else (min(1.0, w / self.span), min(1.0, h / self.span))
        ou, ov = self.rnd.random() * (1 - su), self.rnd.random() * (1 - sv)
        return lambda a, b: ((c + inset + k * (ou + su * a)) / n, (r + inset + k * (ov + sv * (1 - b))) / n)

    # ---- faces
    def face(self, pts, uvs, normals=None, toward=None, mat="atlas"):
        """A convex polygon; `toward` (or the first normal) says which side is out."""
        p = [self.m @ Vector(q) for q in pts]
        r = self.m.to_3x3()
        g = Vector((0, 0, 0))
        for i in range(1, len(p) - 1):
            g += (p[i] - p[0]).cross(p[i + 1] - p[0])
        if g.length < 1e-10:
            return
        ns = [(r @ Vector(q)).normalized() for q in normals] if normals else None
        want = r @ Vector(toward) if toward is not None else (sum(ns, Vector((0, 0, 0))) if ns else g)
        if g.dot(want) < 0:
            p.reverse()
            uvs = list(reversed(uvs))
            g = -g
            if ns:
                ns.reverse()
        if ns is None:
            ns = [g.normalized()] * len(p)
        out = self.cur[3].setdefault(mat, [])
        for i in range(1, len(p) - 1):
            if (p[i] - p[0]).cross(p[i + 1] - p[0]).length > 1e-10:
                out.append([(p[k], ns[k], uvs[k]) for k in (0, i, i + 1)])

    def quad(self, pts, cell, w, h, normals=None, toward=None, fit=False, mat="atlas"):
        """pts: bottom left, bottom right, top right, top left as seen from outside."""
        f = self.rect(cell, w, h, fit)
        self.face(pts, [f(0, 0), f(1, 0), f(1, 1), f(0, 1)], normals, toward, mat)

    def box(self, c, s, cell, bevel=0.006, rot=(0, 0, 0), edge="edge", faces=None, fit=(), mat="atlas", skip=()):
        """A box with worn, rounded-looking corners. `faces` gives a face its own cell: {"+z": "L:AMMO"}; faces in
        `fit` show the whole cell; faces in `skip` are left out (hidden ones)."""
        faces = faces or {}
        h = [s[0] / 2, s[1] / 2, s[2] / 2]
        bv = min(bevel, min(h) * 0.8)
        ax = [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))]
        with self.at(c, rot):
            for a in range(3):
                for sg in (1, -1):
                    nm = ("+" if sg > 0 else "-") + "xyz"[a]
                    if nm in skip:
                        continue
                    n = ax[a] * sg
                    up = Vector((0, 0, -1)) if a == 1 else Vector((0, 1, 0))
                    u = up.cross(n)
                    iu = max(range(3), key=lambda i: abs(u[i]))
                    iv = max(range(3), key=lambda i: abs(up[i]))
                    hu, hv = h[iu] - bv, h[iv] - bv
                    o = n * h[a]
                    self.quad([o - u * hu - up * hv, o + u * hu - up * hv, o + u * hu + up * hv, o - u * hu + up * hv],
                              faces.get(nm, cell), hu * 2, hv * 2, toward=n, fit=nm in fit, mat=mat)
            if bv <= 0:
                return
            for a in range(3):
                for b in range(a + 1, 3):
                    c3 = 3 - a - b
                    for sa in (1, -1):
                        for sb in (1, -1):
                            na, nb = ax[a] * sa, ax[b] * sb
                            p = na * h[a] + nb * (h[b] - bv)
                            q = na * (h[a] - bv) + nb * h[b]
                            e = ax[c3] * (h[c3] - bv)
                            self.quad([p - e, q - e, q + e, p + e], edge, bv, h[c3], normals=[na, nb, nb, na], mat=mat)
            f = self.rect(edge, 0.01, 0.01)
            for sx in (1, -1):
                for sy in (1, -1):
                    for sz in (1, -1):
                        n = [ax[0] * sx, ax[1] * sy, ax[2] * sz]
                        k = [Vector((sx * (h[0] - (0 if i == 0 else bv)), sy * (h[1] - (0 if i == 1 else bv)),
                                     sz * (h[2] - (0 if i == 2 else bv)))) for i in range(3)]
                        self.face(k, [f(0, 0), f(1, 0), f(0.5, 1)], normals=n, mat=mat)

    def lathe(self, prof, segs, cell, crease=38.0, fit=False, mat="atlas", start=0.0):
        """Turn [(r, z) or (r, z, cell)] about +z of the present frame. The cell of a point is that of the band
        starting there. Goes from the back to the front; a band may turn inwards (bores)."""
        n = len(prof)
        band = []
        for i in range(n - 1):
            dr, dz = prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1]
            L = math.hypot(dr, dz)
            band.append((dz / L, -dr / L) if L > 1e-9 else None)
        ang = [start + 2 * math.pi * i / segs for i in range(segs + 1)]
        cs = [(math.cos(a), math.sin(a)) for a in ang]

        def nrm(i, end):
            me, j = band[i], i + (1 if end else -1)
            if 0 <= j < len(band) and band[j] is not None:
                o = band[j]
                if me[0] * o[0] + me[1] * o[1] > math.cos(math.radians(crease)):
                    s = (me[0] + o[0], me[1] + o[1])
                    k = math.hypot(*s)
                    return (s[0] / k, s[1] / k)
            return me

        for i in range(n - 1):
            if band[i] is None:
                continue
            r0, z0, r1, z1 = prof[i][0], prof[i][1], prof[i + 1][0], prof[i + 1][1]
            cl = prof[i][2] if len(prof[i]) > 2 else cell
            n0, n1 = nrm(i, False), nrm(i, True)
            f = self.rect(cl, 2 * math.pi * max(r0, r1), math.hypot(r1 - r0, z1 - z0), fit)
            if min(r0, r1) < 1e-6 and max(r0, r1) > 1e-6:      # a disc end: one flat polygon
                r = max(r0, r1)
                z = z0 if r0 > r1 else z1
                if abs(z1 - z0) < 1e-6:
                    g = self.rect(cl, 2 * r, 2 * r, fit)
                    sg = band[i][1]
                    self.face([(c * r, s * r, z) for c, s in cs[:-1]],
                              [g(0.5 + 0.5 * c, 0.5 + 0.5 * s) for c, s in cs[:-1]], toward=(0, 0, sg), mat=mat)
                    continue
            for k in range(segs):
                (c0, s0), (c1, s1) = cs[k], cs[k + 1]
                a, b = k / segs, (k + 1) / segs
                self.face([(c0 * r0, s0 * r0, z0), (c1 * r0, s1 * r0, z0), (c1 * r1, s1 * r1, z1), (c0 * r1, s0 * r1, z1)],
                          [f(a, 0), f(b, 0), f(b, 1), f(a, 1)],
                          normals=[(c0 * n0[0], s0 * n0[0], n0[1]), (c1 * n0[0], s1 * n0[0], n0[1]),
                                   (c1 * n1[0], s1 * n1[0], n1[1]), (c0 * n1[0], s0 * n1[0], n1[1])], mat=mat)

    def tube(self, a, b, r, cell, segs=10, cap=True, edge="edge", ch=0.0, bore=0.0, fit=False, mat="atlas"):
        """A round bar from a to b: chamfer `ch` at the ends, an open bore of radius `bore` at the b end."""
        with self.along(a, b) as L:
            p = []
            if cap:
                p += [(0, 0, cell)]
                p += [(r - ch, 0, edge), (r, ch, cell)] if ch else [(r, 0, cell)]
            else:
                p += [(r, 0, cell)]
            if ch:
                p += [(r, L - ch, edge), (r - ch, L, edge if bore else cell)]
            else:
                p += [(r, L, edge if bore else cell)]
            if bore:
                p += [(bore, L, "black"), (bore, L - bore * 2.5, "black"), (0, L - bore * 2.5)]
            elif cap:
                p += [(0, L)]
            self.lathe(p, segs, cell, fit=fit, mat=mat)

    def sweep(self, pts, r, cell, segs=8, closed=False, cap=True, mat="atlas"):
        """A bent bar through the points."""
        P = [Vector(p) for p in pts]
        n = len(P)
        T = []
        for i in range(n):
            a = P[(i - 1) % n] if closed or i > 0 else P[i]
            b = P[(i + 1) % n] if closed or i < n - 1 else P[i]
            T.append((b - a).normalized())
        x = (Vector((0, 1, 0)) if abs(T[0].y) < 0.9 else Vector((1, 0, 0))).cross(T[0]).normalized()
        R = []
        for i in range(n):
            x = (x - T[i] * x.dot(T[i])).normalized()
            y = T[i].cross(x)
            R.append([x * math.cos(2 * math.pi * k / segs) + y * math.sin(2 * math.pi * k / segs) for k in range(segs)])
        run = 0.0
        tot = sum((P[(i + 1) % n] - P[i]).length for i in range(n if closed else n - 1))
        f = self.rect(cell, 2 * math.pi * r, tot)
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            L = (P[j] - P[i]).length
            v0, v1 = run / tot, (run + L) / tot
            run += L
            for k in range(segs):
                q = (k + 1) % segs
                self.face([P[i] + R[i][k] * r, P[i] + R[i][q] * r, P[j] + R[j][q] * r, P[j] + R[j][k] * r],
                          [f(k / segs, v0), f((k + 1) / segs, v0), f((k + 1) / segs, v1), f(k / segs, v1)],
                          normals=[R[i][k], R[i][q], R[j][q], R[j][k]], mat=mat)
        if cap and not closed:
            for i, sg in ((0, -1), (n - 1, 1)):
                g = self.rect(cell, 2 * r, 2 * r)
                self.face([P[i] + R[i][k] * r for k in range(segs)],
                          [g(0.5 + 0.5 * math.cos(2 * math.pi * k / segs), 0.5 + 0.5 * math.sin(2 * math.pi * k / segs)) for k in range(segs)],
                          toward=T[i] * sg, mat=mat)

    def plate(self, outline, t, cell, bevel=0.004, edge="edge", wall=None, fit=False, back=True, walls=True, back_cell=None):
        """A flat plate cut to `outline` [(x, y)] in the frame's xy plane, `t` thick about z = 0."""
        o = [Vector((p[0], p[1])) for p in outline]
        n = len(o)
        area = sum(o[i].x * o[(i + 1) % n].y - o[(i + 1) % n].x * o[i].y for i in range(n))
        if area < 0:
            o.reverse()
        en = []
        for i in range(n):
            d = (o[(i + 1) % n] - o[i]).normalized()
            en.append(Vector((d.y, -d.x)))
        ins = []
        for i in range(n):
            a, b = en[i - 1], en[i]
            k = max(0.35, 1.0 + a.dot(b))
            ins.append(o[i] - (a + b) * (bevel / k))
        x0, x1 = min(p.x for p in o), max(p.x for p in o)
        y0, y1 = min(p.y for p in o), max(p.y for p in o)
        w, h = x1 - x0, y1 - y0
        tri = tessellate_polygon([[Vector((p.x, p.y, 0)) for p in ins]])
        hz = t / 2
        for sg in ((1, -1) if back else (1,)):
            cc = cell if sg > 0 else (back_cell or cell)
            f = self.rect(cc, w, h, fit)
            for tr in tri:
                self.face([(ins[i].x, ins[i].y, sg * hz) for i in tr],
                          [f((ins[i].x - x0) / w if sg > 0 else 1 - (ins[i].x - x0) / w, (ins[i].y - y0) / h) for i in tr],
                          toward=(0, 0, sg))
        zb = max(0.0, hz - bevel)
        for i in range(n):
            j = (i + 1) % n
            e = (en[i].x, en[i].y, 0)
            L = (o[j] - o[i]).length
            if walls and zb > 0:
                self.quad([(o[i].x, o[i].y, -zb), (o[j].x, o[j].y, -zb), (o[j].x, o[j].y, zb), (o[i].x, o[i].y, zb)],
                          wall or edge, L, t, toward=e)
            if bevel > 0:
                for sg in ((1, -1) if back else (1,)):
                    z = (0, 0, sg)
                    self.quad([(o[i].x, o[i].y, sg * zb), (o[j].x, o[j].y, sg * zb), (ins[j].x, ins[j].y, sg * hz),
                               (ins[i].x, ins[i].y, sg * hz)], edge, L, bevel, normals=[e, e, z, z])

    def bolt(self, pos, n, r=0.009, cell="chrome", h=None):
        """A hexagon bolt head (a square one if it is tiny)."""
        n = Vector(n).normalized()
        with self.along(pos, Vector(pos) + n):
            self.lathe([(r, 0, cell), (r * 0.92, h or r * 0.8, cell), (0, h or r * 0.8)], 6 if r > 0.0088 else 4, cell, crease=5)

    def bolts(self, pts, n, r=0.009, cell="chrome"):
        for p in pts:
            self.bolt(p, n, r, cell)

    def weld(self, a, b, up, r=0.007):
        """A bead of weld from a to b in the corner facing `up`."""
        a, b, u = Vector(a), Vector(b), Vector(up).normalized()
        s = u.cross((b - a).normalized()) * r
        t = u * r * 0.8
        self.quad([a - s, b - s, b + t, a + t], "weld", 0.1, 0.1, normals=[-s, -s, u, u])
        self.quad([a + t, b + t, b + s, a + s], "weld", 0.1, 0.1, normals=[u, u, s, s])

    def spring(self, a, b, r, wire, turns, cell="edge", per=8, segs=4):
        """A coil spring."""
        with self.along(a, b) as L:
            n = int(turns * per)
            self.sweep([(math.cos(2 * math.pi * i / per) * r, math.sin(2 * math.pi * i / per) * r, L * i / n) for i in range(n + 1)],
                       wire, cell, segs, cap=False)

    # ---- output
    def tris(self):
        return sum(len(t) for n in self.nodes for t in n[3].values())

    def bounds(self):
        ps = [c[0] for n in self.nodes for t in n[3].values() for tr in t for c in tr]
        return [min(p[i] for p in ps) for i in range(3)], [max(p[i] for p in ps) for i in range(3)]

    def bake(self, dist=0.22, floor=0.42, rays=40, ground=None):
        """Ambient occlusion by ray casting -> a grey per corner."""
        vs, fs = [], []
        for n in self.nodes:
            for t in n[3].values():
                for tr in t:
                    k = len(vs)
                    vs += [c[0] for c in tr]
                    fs.append((k, k + 1, k + 2))
        if ground is not None:
            k = len(vs)
            vs += [Vector((-20, ground, -20)), Vector((-20, ground, 20)), Vector((20, ground, 20)), Vector((20, ground, -20))]
            fs += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        bvh = BVHTree.FromPolygons(vs, fs)
        dirs = []
        g = math.pi * (3 - math.sqrt(5))
        for i in range(rays):
            z = math.sqrt(1 - (i + 0.5) / rays)         # cosine weighted
            r = math.sqrt(1 - z * z)
            dirs.append((r * math.cos(g * i), r * math.sin(g * i), z))
        memo = {}

        def ao(p, n):
            key = tuple(round(x, 4) for x in p) + tuple(round(x, 2) for x in n)
            if key in memo:
                return memo[key]
            x = (Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).cross(n).normalized()
            y = n.cross(x)
            o = p + n * 0.003
            s = 0.0
            for a, b, c in dirs:
                h = bvh.ray_cast(o, x * a + y * b + n * c, dist)
                s += 1.0 if h[0] is None else (h[3] / dist) * 0.8
            v = floor + (1 - floor) * min(1.0, s / rays * 1.12)
            memo[key] = v
            return v

        self.ao = ao

    def write(self):
        """assets/models/<name>.glb"""
        js = {"asset": {"version": "2.0", "generator": "Medway Drive rg_common.py"}, "scene": 0, "scenes": [{"name": self.name, "nodes": []}],
              "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": [],
              "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
              "images": [{"uri": "../textures/rg/rg_%s.png" % k, "name": "rg_" + k} for k in ("col", "orm", "nrm")],
              "textures": [{"source": i, "sampler": 0} for i in range(3)]}
        binary = bytearray()
        mats = {}

        def view(data, target):
            while len(binary) % 4:
                binary.append(0)
            js["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data), "target": target})
            binary.extend(data)
            return len(js["bufferViews"]) - 1

        def acc(arr, ct, ty, target, norm=False, mm=False):
            a = {"bufferView": view(arr.tobytes(), target), "componentType": ct, "count": len(arr), "type": ty}
            if norm:
                a["normalized"] = True
            if mm:
                a["min"], a["max"] = [float(x) for x in arr.min(0)], [float(x) for x in arr.max(0)]
            js["accessors"].append(a)
            return len(js["accessors"]) - 1

        def material(k):
            if k not in mats:
                if k == "atlas":
                    m = {"name": "rg_atlas", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}},
                         "normalTexture": {"index": 2}}
                else:
                    c = GLOW[k]
                    m = {"name": "rg_glow_" + k, "pbrMetallicRoughness": {"baseColorFactor": [*(0.4 * x for x in c), 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.4},
                         "emissiveFactor": list(c), "extensions": {"KHR_materials_emissive_strength": {"emissiveStrength": 1.3}}}
                    js["extensionsUsed"] = ["KHR_materials_emissive_strength"]
                js["materials"].append(m)
                mats[k] = len(js["materials"]) - 1
            return mats[k]

        nv = 0
        for name, org, parent, bymat in self.nodes:
            po = self.nodes[parent][1] if parent >= 0 else Vector((0, 0, 0))
            nd = {"name": name}
            t = org - po
            if t.length > 1e-7:
                nd["translation"] = [round(x, 6) for x in t]
            prims = []
            for k, trs in bymat.items():
                idx, seen, P, N, U, C = [], {}, [], [], [], []
                for tr in trs:
                    for p, n, uv in tr:
                        q = p - org
                        key = (*(round(x, 5) for x in q), *(round(x, 3) for x in n), round(uv[0], 5), round(uv[1], 5))
                        if key not in seen:
                            seen[key] = len(P)
                            P.append(tuple(q)); N.append(tuple(n)); U.append(uv)
                            C.append(1.0 if k != "atlas" else self.ao(p, n))
                        idx.append(seen[key])
                nv += len(P)
                c = (np.clip(np.array(C), 0, 1) * 255 + 0.5).astype(np.uint8)
                at = {"POSITION": acc(np.array(P, np.float32), 5126, "VEC3", 34962, mm=True),
                      "NORMAL": acc(np.array(N, np.float32), 5126, "VEC3", 34962),
                      "TEXCOORD_0": acc(np.array(U, np.float32), 5126, "VEC2", 34962)}
                if k == "atlas":
                    at["COLOR_0"] = acc(np.stack([c, c, c, np.full_like(c, 255)], 1), 5121, "VEC4", 34962, norm=True)
                ii = np.array(idx, np.uint32 if len(P) > 65535 else np.uint16)
                prims.append({"attributes": at, "indices": acc(ii, 5125 if len(P) > 65535 else 5123, "SCALAR", 34963), "material": material(k)})
            if prims:
                js["meshes"].append({"name": self.name + "_" + name, "primitives": prims})
                nd["mesh"] = len(js["meshes"]) - 1
            js["nodes"].append(nd)
            i = len(js["nodes"]) - 1
            if parent >= 0:
                js["nodes"][parent].setdefault("children", []).append(i)
            else:
                js["scenes"][0]["nodes"].append(i)
        while len(binary) % 4:
            binary.append(0)
        js["buffers"] = [{"byteLength": len(binary)}]
        j = json.dumps(js, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        path = os.path.join(MODELS, self.name + ".glb")
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(binary)))
            f.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
            f.write(struct.pack("<II", len(binary), 0x004E4942) + bytes(binary))
        lo, hi = self.bounds()
        log("%s: %d tris, %d verts, %d KB, %s, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (
            self.name, self.tris(), nv, os.path.getsize(path) // 1024,
            "+".join("%s %d" % (n[0], sum(len(t) for t in n[3].values())) for n in self.nodes),
            lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))


# ============================================================================================ previews

def load_glb(path, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1)):
    """Bring a .glb back in, as the game will read it, at a game-space place. Returns its new objects."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    top = bpy.data.objects.new("_top", None)
    bpy.context.scene.collection.objects.link(top)
    for o in new:
        if o.parent is None:
            o.parent = top
    top.location = (pos[0], -pos[2], pos[1])
    top.rotation_euler = (0, 0, math.radians(yaw))
    top.scale = (scale[0], scale[2], scale[1])
    for m in {s.material for o in new if o.type == "MESH" for s in o.material_slots if s.material}:
        if not m.name.startswith("rg_atlas") or m.node_tree.nodes.get("_ao"):
            continue
        nt = m.node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        src = next((l.from_socket for l in nt.links if l.to_socket == b.inputs["Base Color"]), None)
        if src is None or src.node.type in ("MIX", "MIX_RGB"):
            continue                       # the importer has already multiplied the vertex colours in
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.name = "_ao"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(src, mix.inputs[6])
        nt.links.new(vc.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return new


def wipe():
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.lights, bpy.data.cameras):
        for x in list(coll):
            coll.remove(x)
