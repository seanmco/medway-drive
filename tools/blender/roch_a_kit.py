# Helpers for the Rochester High Street buildings of part A (west end): pieces laid on a wall given by its mapped
# end points. `Wall` maps (u along the wall from the left as seen from the street, o metres out from it, z) to
# Blender space; walls may be straight, bent (a railway line) or an arc (the Royal Crown's corner). Pieces are
# collected per material and only made into objects at the end, without the faces nobody can see (walls' backs).
import math, bpy
from mathutils import Vector
import kit

GAME = {   # preview-only copies of the materials scripts/lm_roch_a.gd registers
    "ra_buff": ("stock_brick_gemini", 0.78, "#a2936f"),
    "ra_buff2": ("stock_brick_gemini", 0.78, "#ad9d74"),
    "ra_orange": ("brick_bridge_gemini", 0.55, "#7f4f3f"),
    "ra_wall": ("Bricks097", 0.6, "#4f453b"),
    "ra_walldk": ("Bricks097", 0.6, "#473d34"),
    "ra_ring": ("Bricks097", 0.6, "#6e6759"),
    "ra_wallred": ("brick_bridge_gemini", 0.55, "#8a5846"),
    "ra_tower": ("brick_bridge_gemini", 0.55, "#623a2f"),
    "ra_brown": ("Bricks097", 0.6, "#54442f"),
    "ra_wing": ("Bricks097", 0.6, "#6c4d3c"),
    "ra_guild": ("Bricks097", 0.6, "#5c4335"),
    "ra_next": ("Bricks097", 0.6, "#5f4a3b"),
    "ra_tile": ("clay_roof_tiles_02", 0.5, "#694a3d"),
    "ra_slate": ("roof_slates_02", 0.4, "#4d5055"),
    "ra_mansard": ("clay_roof_tiles_02", 0.5, "#4a3c36")}
for _k, _v in GAME.items():
    kit.GAME_TEX[_k] = _v
    kit.TINT_PREVIEW[_k] = _v[2]
kit.TINT_PREVIEW["ra_lit"] = "#8a8f92"
kit.TINT_PREVIEW["ra_lamp"] = "#e3dfd0"      # an opal lamp, alight after dark

M = {}
ORG = [0.0, 0.0, 0.0]       # game x, z and height of the model's origin


def start(x, z, y):
    kit.reset()
    M.clear()
    ORG[:] = [x, z, y]


def g2b(p):
    return Vector((p[0] - ORG[0], -(p[1] - ORG[1])))


def emit(key, verts, faces):
    vs, fs = M.setdefault(key, ([], []))
    b = len(vs)
    vs.extend(tuple(v) for v in verts)
    fs.extend(tuple(b + i for i in f) for f in faces)


def flush():
    for key, (vs, fs) in M.items():
        me = bpy.data.meshes.new(key)
        me.from_pydata(vs, [], fs)
        ob = bpy.data.objects.new("part", me)
        me.materials.append(kit.mat(key))
        bpy.context.collection.objects.link(ob)
    M.clear()


def val(z, u):
    return z(u) if callable(z) else z


class Wall:
    def __init__(self, pts, arc=None, blender=False):
        """pts: game (x, z) points from left to right seen from outside. arc=(centre, radius, a0, a1): an arc
        in Blender space instead (angles run left to right)."""
        self.arc = arc
        if arc:
            self.c, self.r, self.a0, self.a1 = Vector(arc[0]), arc[1], arc[2], arc[3]
            self.L = abs(self.a1 - self.a0) * self.r
            self.s = [0.0, self.L]
            return
        self.p = [Vector(q) if blender else g2b(q) for q in pts]
        self.s = [0.0]
        for i in range(1, len(self.p)):
            self.s.append(self.s[-1] + (self.p[i] - self.p[i - 1]).length)
        self.L = self.s[-1]

    def P(self, u, o, z):
        if self.arc:
            a = self.a0 + (self.a1 - self.a0) * u / self.L
            return (self.c.x + math.cos(a) * (self.r + o), self.c.y + math.sin(a) * (self.r + o), z)
        n = len(self.p)
        for i in range(1, n - 1):
            if abs(u - self.s[i]) < 1e-4:
                n0, n1 = self.N(i - 1), self.N(i)
                m = (n0 + n1).normalized()
                q = self.p[i] + m * (o / max(m.dot(n0), 0.3))
                return (q.x, q.y, z)
        i = 0
        while i < n - 2 and u > self.s[i + 1]:
            i += 1
        d = (self.p[i + 1] - self.p[i]).normalized()
        q = self.p[i] + d * (u - self.s[i]) + self.N(i) * o
        return (q.x, q.y, z)

    def N(self, i):
        d = (self.p[i + 1] - self.p[i]).normalized()
        return Vector((d.y, -d.x))

    def cuts(self, u0, u1):
        if self.arc:
            n = max(1, int(math.ceil((u1 - u0) / 0.75)))
            return [u0 + (u1 - u0) * i / n for i in range(n + 1)]
        return [u0] + [s for s in self.s[1:-1] if u0 + 1e-3 < s < u1 - 1e-3] + [u1]


def bx(w, key, u0, u1, z0, z1, o0, o1, back=False, ends=True, top=True, bottom=True):
    """A box on a wall from u0 to u1, z0 to z1 (either may be a function of u), o0 to o1 out from it."""
    c = w.cuts(u0, u1)
    v, f = [], []
    for u in c:
        a, b = val(z0, u), val(z1, u)
        v += [w.P(u, o1, a), w.P(u, o1, b), w.P(u, o0, b), w.P(u, o0, a)]
    for i in range(len(c) - 1):
        p, q = i * 4, i * 4 + 4
        f.append((p, q, q + 1, p + 1))
        if top:
            f.append((p + 1, q + 1, q + 2, p + 2))
        if bottom:
            f.append((p + 3, q + 3, q, p))
        if back:
            f.append((p + 2, q + 2, q + 3, p + 3))
    if ends:
        e = (len(c) - 1) * 4
        f.append((0, 1, 2, 3))
        f.append((e + 3, e + 2, e + 1, e))
    emit(key, v, f)


def pg(w, key, pts, o0, o1, back=False, sides=True):
    """A polygon in the wall's plane (u, z), anticlockwise seen from outside, from o0 out to o1."""
    n = len(pts)
    v = [w.P(u, o1, z) for u, z in pts]
    f = [tuple(range(n))]
    if sides or back:
        v += [w.P(u, o0, z) for u, z in pts]
    if sides:
        for i in range(n):
            j = (i + 1) % n
            f.append((i, n + i, n + j, j))
    if back:
        f.append(tuple(range(2 * n - 1, n - 1, -1)))
    emit(key, v, f)


def xp(w, key, u0, u1, prof, ends=True):
    """A profile in (o, z), any winding, drawn out along the wall from u0 to u1 (roofs, cornices)."""
    n = len(prof)
    if sum(prof[i][0] * prof[(i + 1) % n][1] - prof[(i + 1) % n][0] * prof[i][1] for i in range(n)) < 0:
        prof = prof[::-1]
    c = w.cuts(u0, u1)
    v, f = [], []
    for u in c:
        v += [w.P(u, o, z) for o, z in prof]
    for k in range(len(c) - 1):
        for i in range(n):
            j = (i + 1) % n
            f.append((k * n + i, k * n + n + i, k * n + n + j, k * n + j))
    if ends:
        f.append(tuple(range(n)))
        f.append(tuple(reversed(range((len(c) - 1) * n, len(c) * n))))
    emit(key, v, f)


def arc(ul, ur, zs, rise, n=6):
    """Points of a segmental arch from left to right: springing at zs, `rise` to the crown."""
    if rise <= 0.001:
        return [(ul, zs), (ur, zs)]
    h = (ur - ul) / 2.0
    r = (h * h + rise * rise) / (2 * rise)
    a = math.asin(min(1.0, h / r))
    um = (ul + ur) / 2.0
    zc = zs + rise - r
    return [(um + r * math.sin(-a + 2 * a * i / n), zc + r * math.cos(-a + 2 * a * i / n)) for i in range(n + 1)]


def op(u, w, z0, z1, rise=0.0, **kw):
    d = dict(u=u, w=w, z0=z0, z1=z1, rise=rise)
    d.update(kw)
    return d


def row(w, key, u0, u1, z0, z1, ops, t=0.14, n=6):
    """One storey's brick skin, `t` thick on the wall face, with real openings cut in it."""
    at = u0
    for q in sorted(ops, key=lambda q: q["u"]):
        a, b = q["u"] - q["w"] / 2, q["u"] + q["w"] / 2
        if a - at > 0.01:
            bx(w, key, at, a, z0, z1, 0, t, top=False, bottom=False)
        if q["z0"] - val(z0, q["u"]) > 0.01:
            bx(w, key, a, b, z0, q["z0"], 0, t, ends=False, bottom=False)
        pts = [(a, val(z1, a))] + arc(a, b, q["z1"] - q["rise"], q["rise"], q.get("n", n)) + [(b, val(z1, b))]
        pg(w, key, pts, 0, t)
        at = b
    if u1 - at > 0.01:
        bx(w, key, at, u1, z0, z1, 0, t, top=False, bottom=False)


def glaze(w, q, frame="#e9e8e2", glass="glass", bars=(1, 1), sill=None, fw=0.07, o=0.02, sill_o=0.24, n=6):
    """Glass, frame and glazing bars set back in an opening made by row()."""
    a, b, z0, zs, r = q["u"] - q["w"] / 2, q["u"] + q["w"] / 2, q["z0"], q["z1"] - q["rise"], q["rise"]
    n = q.get("n", n)
    if q.get("lit"):              # shows a warm light after dark (scripts/lm_roch_a.gd)
        glass = "ra_lit"
    pg(w, glass, [(a, z0), (b, z0)] + arc(a, b, zs, r, n)[::-1], 0, o, sides=False)
    if frame:
        bx(w, frame, a, a + fw, z0, zs, o, o + 0.05, bottom=False)
        bx(w, frame, b - fw, b, z0, zs, o, o + 0.05, bottom=False)
        bx(w, frame, a, b, z0, z0 + fw, o, o + 0.05, ends=False, bottom=False)
        if r > 0.001:
            hd = arc(a, b, zs, r, n)
            pg(w, frame, [(u, z - fw * 1.3) for u, z in hd] + hd[::-1], o, o + 0.05, sides=False)
        else:
            bx(w, frame, a, b, zs - fw, zs, o, o + 0.05, ends=False, top=False)
        for i in range(1, bars[0] + 1):
            c = a + (b - a) * i / (bars[0] + 1)
            bx(w, frame, c - 0.02, c + 0.02, z0, q["z1"] - 0.04, o, o + 0.035, ends=False, top=False, bottom=False)
        for i in range(1, bars[1] + 1):
            c = z0 + (q["z1"] - z0) * i / (bars[1] + 1)
            bx(w, frame, a, b, c - 0.03, c + 0.03, o, o + 0.045, ends=False, top=False, bottom=False)
    if sill:
        bx(w, sill, a - 0.1, b + 0.1, z0 - 0.13, z0, 0.0, sill_o)


def stack(w, key, u, o, z0, z1, su, so, pots=2, pot="#a85c3e"):
    """A chimney stack centred at (u, o) with an oversailing head and clay pots."""
    bx(w, key, u - su / 2, u + su / 2, z0, z1 - 0.55, o - so / 2, o + so / 2, back=True, bottom=False, top=False)
    bx(w, key, u - su / 2 - 0.07, u + su / 2 + 0.07, z1 - 0.55, z1 - 0.3, o - so / 2 - 0.07, o + so / 2 + 0.07, back=True)
    bx(w, key, u - su / 2 - 0.15, u + su / 2 + 0.15, z1 - 0.3, z1, o - so / 2 - 0.15, o + so / 2 + 0.15, back=True)
    for i in range(pots):
        c = u + (i - (pots - 1) / 2.0) * (su / max(pots, 1)) * 0.85
        x, y, _ = w.P(c, o, 0)
        cyl(pot, x, y, z1, 0.4, 0.12, 6, 0.1)


def cyl(key, x, y, z0, h, r, n=10, r1=None, top=True, turn=0.0):
    r1 = r if r1 is None else r1
    v = [(x + math.cos(turn + math.tau * i / n) * r, y + math.sin(turn + math.tau * i / n) * r, z0) for i in range(n)]
    v += [(x + math.cos(turn + math.tau * i / n) * r1, y + math.sin(turn + math.tau * i / n) * r1, z0 + h) for i in range(n)]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    if top:
        f.append(tuple(range(n, 2 * n)))
    emit(key, v, f)


def ccw(r):
    a = sum(r[i].x * r[(i + 1) % len(r)].y - r[(i + 1) % len(r)].x * r[i].y for i in range(len(r)))
    return r if a > 0 else r[::-1]


def ring_xy(pts):
    """Game outline -> Blender plan points, anticlockwise."""
    return ccw([g2b(p) for p in pts])


def inset(r, d):
    out = []
    n = len(r)
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        e0, e1 = (b - a).normalized(), (c - b).normalized()
        n0, n1 = Vector((-e0.y, e0.x)), Vector((-e1.y, e1.x))
        m = (n0 + n1).normalized()
        out.append(b + m * (d / max(m.dot(n0), 0.25)))
    return out


def loft(key, lo, z0, hi, z1):
    n = len(lo)
    v = [(p.x, p.y, z0) for p in lo] + [(p.x, p.y, z1) for p in hi]
    emit(key, v, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])


def cap(key, r, z, down=False):
    f = tuple(range(len(r)))
    emit(key, [(p.x, p.y, z) for p in r], [f[::-1] if down else f])


def letters(w, key, text, uc, z, size, o0, o1, width=None, res=1):
    """Raised lettering centred at uc, from the built-in Blender font."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = text
    cu.size = size
    cu.resolution_u = res
    cu.align_x = "CENTER"
    cu.fill_mode = "FRONT"
    ob = bpy.data.objects.new("t", cu)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.update()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    vs = [v.co.copy() for v in me.vertices]
    fs = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob, do_unlink=True)
    span = max(v.x for v in vs) - min(v.x for v in vs)
    k = width / span if width else 1.0
    out = []
    for f in fs:
        n = len(f)
        a = sum(vs[f[i]].x * vs[f[(i + 1) % n]].y - vs[f[(i + 1) % n]].x * vs[f[i]].y for i in range(n))
        out.append(f if a > 0 else f[::-1])
    emit(key, [w.P(uc + v.x * k, o1, z + v.y) for v in vs], out)
    edge = {}                       # the rim: edges used by one face only
    for f in out:
        for i in range(len(f)):
            e = (f[i], f[(i + 1) % len(f)])
            if (e[1], e[0]) in edge:
                del edge[(e[1], e[0])]
            else:
                edge[e] = 1
    v2, f2 = [], []
    for i, j in edge:
        b = len(v2)
        a, c = vs[i], vs[j]
        v2 += [w.P(uc + a.x * k, o1, z + a.y), w.P(uc + a.x * k, o0, z + a.y),
               w.P(uc + c.x * k, o0, z + c.y), w.P(uc + c.x * k, o1, z + c.y)]
        f2.append((b, b + 1, b + 2, b + 3))
    emit(key, v2, f2)


def far(name, thin=0.3, small=0.7, above=99.0, drop=("ch_paving",)):
    """A plain copy of the finished model for the distance, as <name>_far.glb: small and thin loose parts are left
    out and everything is one surface with vertex colours ("ra_far"), plus the windows lit after dark ("ra_lit").
    Colours are stored as they are written (#rrggbb / 255); scripts/lm_roch_a.gd reads them as sRGB."""
    import bmesh, os
    ob = bpy.data.objects[name]
    me = ob.data
    names = [m.name for m in me.materials]
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.split_edges(bm, edges=[e for e in bm.edges if len({f.material_index for f in e.link_faces}) > 1])
    bm.faces.ensure_lookup_table()
    seen, gone = set(), []
    for f0 in bm.faces:                                # loose parts, each of one material
        if f0.index in seen:
            continue
        seen.add(f0.index)
        part, todo = [], [f0]
        while todo:
            f = todo.pop()
            part.append(f)
            for e in f.edges:
                for o in e.link_faces:
                    if o.index not in seen and o.material_index == f0.material_index:
                        seen.add(o.index)
                        todo.append(o)
        # size along the part's own longest horizontal direction, across it, and up
        pts = [v.co for f in part for v in f.verts]
        c = pts[0]
        q = max(pts, key=lambda p: (p.xy - c.xy).length)
        ax = q.xy - c.xy
        ax = ax.normalized() if ax.length > 1e-6 else Vector((1.0, 0.0))
        ay = Vector((-ax.y, ax.x))
        s = sorted([max(g(p) for p in pts) - min(g(p) for p in pts)
                    for g in (lambda p: p.xy.dot(ax), lambda p: p.xy.dot(ay), lambda p: p.z)], reverse=True)
        if min(p.z for p in pts) > above and s[0] > 0.5:         # roof lanterns keep their posts
            continue
        if s[0] < small or (s[1] < thin and s[0] < 4.0):
            gone += part
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if names[f.material_index] in drop], context="FACES")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    me2 = bpy.data.meshes.new(name + "_far")
    bm.to_mesh(me2)
    bm.free()
    lit = [n == "ra_lit" for n in names]
    cols = []
    for n in names:
        h = n if n.startswith("#") else "#20262b" if n == "glass" else kit.TINT_PREVIEW.get(n) or kit.GAME_TEX.get(n, (0, 0, "#8a8378"))[2]
        cols.append(kit._hex(h))
    for n in ("ra_far", "ra_lit"):
        me2.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    ca = me2.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for p in me2.polygons:
        k = p.material_index
        for li in p.loop_indices:
            ca.data[li].color = (*cols[k], 1.0)
        p.material_index = 1 if lit[k] else 0
        p.use_smooth = False
    me2.color_attributes.active_color = ca
    ob2 = bpy.data.objects.new(name + "_far", me2)
    bpy.context.collection.objects.link(ob2)
    for o in bpy.context.scene.objects:
        o.select_set(o == ob2)
    bpy.context.view_layer.objects.active = ob2
    kw = {}
    if "export_vertex_color" in bpy.ops.export_scene.gltf.get_rna_type().properties.keys():
        kw = dict(export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(kit.MODELS, name + "_far.glb"), export_format="GLB", use_selection=True,
                              export_materials="EXPORT", export_image_format="NONE", **kw)
    return "%s_far: %d tris" % (name, sum(len(p.vertices) - 2 for p in me2.polygons))
