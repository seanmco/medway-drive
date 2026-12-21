# Medway Drive characters: shared library for tools/blender/char_build.py and char_preview.py.
#
# Bodies and clothes are built as signed distance fields (smooth unions of ellipsoids, round cones and rounded
# boxes, sized in metres), turned into a mesh with surface nets, smoothed and decimated to a game budget, then
# skinned with weights worked out from the same primitives (each primitive belongs to one or two bones). The
# skeleton, the per-pose maths and the clip generator for the animations are here too.
#
# Axes (Blender): x = character's LEFT, -y = character's FRONT, z = up; feet on z = 0. The glTF exporter turns
# this into Godot +Z forward (the usual glTF convention), so in figure.gd (which faces -Z) the imported model
# needs rotation.y = PI. See docs/CHARACTERS.md.
import bpy, bmesh, math, os, sys, time
import numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")
PREVIEWS = os.path.join(HERE, "previews")

_LOG = []
_LOGFILE = [None]
_T0 = [time.time()]


def log_to(path):
    _LOGFILE[0] = path
    with open(path, "w", encoding="utf-8") as f:
        f.write("")


def log(*a):
    s = "[%6.1fs] " % (time.time() - _T0[0]) + " ".join(str(x) for x in a)
    _LOG.append(s)
    if _LOGFILE[0]:
        with open(_LOGFILE[0], "a", encoding="utf-8") as f:
            f.write(s + "\n")


# ============================================================================================ SDF primitives

def _rot(m):
    """3x3 numpy rotation (local -> world) from a mathutils Matrix / Euler / None."""
    if m is None:
        return None
    if isinstance(m, Euler):
        m = m.to_matrix()
    return np.array([[m[i][j] for j in range(3)] for i in range(3)], dtype=np.float64)


def _local(x, y, z, c, R):
    dx, dy, dz = x - c[0], y - c[1], z - c[2]
    if R is None:
        return dx, dy, dz
    return (R[0, 0] * dx + R[1, 0] * dy + R[2, 0] * dz,
            R[0, 1] * dx + R[1, 1] * dy + R[2, 1] * dz,
            R[0, 2] * dx + R[1, 2] * dy + R[2, 2] * dz)


class Prim:
    """A distance primitive. bones: {bone: share} for skin weights. k: blend radius into what is already there.
    sub: carve it out instead of adding it."""
    bones = None
    k = 0.0
    sub = False
    tag = None

    def setup(self, bones=None, k=0.0, sub=False, tag=None):
        if isinstance(bones, str):
            bones = {bones: 1.0}
        self.bones = bones
        self.k = k
        self.sub = sub
        self.tag = tag
        return self


class Ell(Prim):
    def __init__(self, c, r, rot=None, **kw):
        self.c = np.array(c, float)
        self.r = np.array(r, float)
        self.R = _rot(rot)
        self.setup(**kw)

    def bbox(self):
        m = self.r.max()
        return self.c - m, self.c + m

    def d(self, x, y, z):
        lx, ly, lz = _local(x, y, z, self.c, self.R)
        rx, ry, rz = self.r
        k0 = np.sqrt((lx / rx) ** 2 + (ly / ry) ** 2 + (lz / rz) ** 2)
        k1 = np.sqrt((lx / rx ** 2) ** 2 + (ly / ry ** 2) ** 2 + (lz / rz ** 2) ** 2)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Cone(Prim):
    """Round cone (capsule with different end radii) from a to b."""
    def __init__(self, a, b, r1, r2=None, **kw):
        self.a = np.array(a, float)
        self.b = np.array(b, float)
        self.r1 = r1
        self.r2 = r1 if r2 is None else r2
        self.setup(**kw)

    def bbox(self):
        m = max(self.r1, self.r2)
        return np.minimum(self.a, self.b) - m, np.maximum(self.a, self.b) + m

    def d(self, x, y, z):
        a, b, r1, r2 = self.a, self.b, self.r1, self.r2
        ba = b - a
        l2 = float(ba @ ba)
        rr = r1 - r2
        a2 = l2 - rr * rr
        il2 = 1.0 / l2
        px, py, pz = x - a[0], y - a[1], z - a[2]
        yy = px * ba[0] + py * ba[1] + pz * ba[2]
        zz = yy - l2
        qx, qy, qz = px * l2 - ba[0] * yy, py * l2 - ba[1] * yy, pz * l2 - ba[2] * yy
        x2 = qx * qx + qy * qy + qz * qz
        y2 = yy * yy * l2
        z2 = zz * zz * l2
        k = np.sign(rr) * rr * rr * x2
        d1 = np.sqrt(x2 + z2) * il2 - r2
        d2 = np.sqrt(x2 + y2) * il2 - r1
        d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + yy * rr) * il2 - r1
        return np.where(np.sign(zz) * a2 * z2 > k, d1, np.where(np.sign(yy) * a2 * y2 < k, d2, d3))


class RBox(Prim):
    def __init__(self, c, half, rot=None, rad=0.0, **kw):
        self.c = np.array(c, float)
        self.h = np.array(half, float)
        self.R = _rot(rot)
        self.rad = rad
        self.setup(**kw)

    def bbox(self):
        m = np.linalg.norm(self.h)
        return self.c - m, self.c + m

    def d(self, x, y, z):
        lx, ly, lz = _local(x, y, z, self.c, self.R)
        qx = np.abs(lx) - self.h[0] + self.rad
        qy = np.abs(ly) - self.h[1] + self.rad
        qz = np.abs(lz) - self.h[2] + self.rad
        out = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return out + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - self.rad


class CCyl(Prim):
    """Capped (flat-ended) cylinder from a to b, radius r."""
    def __init__(self, a, b, r, **kw):
        self.a = np.array(a, float)
        self.b = np.array(b, float)
        self.r = r
        self.setup(**kw)

    def bbox(self):
        return np.minimum(self.a, self.b) - self.r, np.maximum(self.a, self.b) + self.r

    def d(self, x, y, z):
        ba = self.b - self.a
        baba = float(ba @ ba)
        px, py, pz = x - self.a[0], y - self.a[1], z - self.a[2]
        paba = px * ba[0] + py * ba[1] + pz * ba[2]
        qx, qy, qz = px * baba - ba[0] * paba, py * baba - ba[1] * paba, pz * baba - ba[2] * paba
        xx = np.sqrt(qx * qx + qy * qy + qz * qz) - self.r * baba
        yy = np.abs(paba - baba * 0.5) - baba * 0.5
        x2 = xx * xx
        y2 = yy * yy * baba
        inside = np.maximum(xx, yy) < 0
        dd = np.where(inside, -np.minimum(x2, y2), np.where(xx > 0, x2, 0) + np.where(yy > 0, y2, 0))
        return np.sign(dd) * np.sqrt(np.abs(dd)) / baba


class Torus(Prim):
    """Ring round the z axis (tilted by rot), centre c, ring radius R (or (Rx, Ry) for an oval), tube r."""
    def __init__(self, c, R, r, rot=None, **kw):
        self.c = np.array(c, float)
        self.Rr = (R, R) if np.isscalar(R) else tuple(R)
        self.r = r
        self.R = _rot(rot)
        self.setup(**kw)

    def bbox(self):
        m = max(self.Rr) + self.r
        return self.c - m, self.c + m

    def d(self, x, y, z):
        lx, ly, lz = _local(x, y, z, self.c, self.R)
        rx, ry = self.Rr
        q = np.sqrt((lx / rx) ** 2 + (ly / ry) ** 2)
        rad = np.sqrt(lx * lx + ly * ly)
        ring = rad - rad / np.maximum(q, 1e-6)
        return np.sqrt(ring * ring + lz * lz) - self.r


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def plane(x, y, z, p0, n):
    n = np.array(n, float)
    n = n / np.linalg.norm(n)
    return (x - p0[0]) * n[0] + (y - p0[1]) * n[1] + (z - p0[2]) * n[2]


def mirror_prim(p):
    """The same primitive on the other side (x -> -x), Left <-> Right bones."""
    import copy
    q = copy.deepcopy(p)
    M = np.diag([-1.0, 1.0, 1.0])
    for att in ("c", "a", "b"):
        if hasattr(q, att):
            v = getattr(q, att).copy()
            v[0] = -v[0]
            setattr(q, att, v)
    if getattr(q, "R", None) is not None:
        q.R = M @ q.R @ M
    if q.bones:
        q.bones = {swap_side(b): w for b, w in q.bones.items()}
    return q


def swap_side(name):
    if name.startswith("Left"):
        return "Right" + name[4:]
    if name.startswith("Right"):
        return "Left" + name[5:]
    return name


# ============================================================================================ grids

class Grid:
    def __init__(self, lo, hi, h):
        self.h = h
        self.lo = np.array(lo, float)
        self.n = (np.ceil((np.array(hi, float) - self.lo) / h).astype(int) + 1)
        self.ax = [(self.lo[i] + np.arange(self.n[i]) * h) for i in range(3)]

    def coords(self, sl=None):
        if sl is None:
            sl = (slice(0, self.n[0]), slice(0, self.n[1]), slice(0, self.n[2]))
        x = self.ax[0][sl[0]][:, None, None]
        y = self.ax[1][sl[1]][None, :, None]
        z = self.ax[2][sl[2]][None, None, :]
        return x, y, z

    def full(self):
        x, y, z = self.coords()
        return np.broadcast_arrays(x, y, z)

    def slices(self, lo, hi):
        i0 = np.clip(np.floor((np.array(lo) - self.lo) / self.h).astype(int), 0, self.n - 1)
        i1 = np.clip(np.ceil((np.array(hi) - self.lo) / self.h).astype(int) + 1, 0, self.n)
        if np.any(i1 <= i0):
            return None
        return tuple(slice(int(i0[i]), int(i1[i])) for i in range(3))


def prims_grid(prims, G, init=1.0, margin=0.1):
    """Distance field of a primitive list on grid G (each primitive only touches its own box, so far-away
    values are clamped; they stay correct within `margin` of the surface)."""
    F = np.full(tuple(G.n), init, dtype=np.float32)
    for p in prims:
        lo, hi = p.bbox()
        m = max(p.k, margin)
        sl = G.slices(lo - m, hi + m)
        if sl is None:
            continue
        x, y, z = G.coords(sl)
        d = p.d(x, y, z).astype(np.float32)
        if p.sub:
            F[sl] = smax(F[sl], -d, p.k)
        else:
            F[sl] = smin(F[sl], d, p.k)
    return F


def prims_points(prims, P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    F = np.full(len(P), 1.0)
    for p in prims:
        d = p.d(x, y, z)
        F = smax(F, -d, p.k) if p.sub else smin(F, d, p.k)
    return F


# ============================================================================================ surface nets

def surface_nets(F, G):
    """Quad mesh of the zero level of F (negative inside). Returns verts (N,3), quads (M,4)."""
    n = np.array(F.shape)
    cell_ids = []
    cell_pts = []
    edges = []  # (axis, i, j, k, inside_low)
    for ax in range(3):
        s0 = [slice(None)] * 3
        s1 = [slice(None)] * 3
        s0[ax] = slice(0, n[ax] - 1)
        s1[ax] = slice(1, n[ax])
        a = F[tuple(s0)]
        b = F[tuple(s1)]
        m = (a < 0) != (b < 0)
        idx = np.nonzero(m)
        av = a[idx].astype(np.float64)
        bv = b[idx].astype(np.float64)
        t = av / (av - bv)
        base = np.stack(idx, axis=1).astype(np.float64)
        pt = base.copy()
        pt[:, ax] += t
        o = [q for q in range(3) if q != ax]
        I = np.stack(idx, axis=1)
        for d1 in (0, 1):
            for d2 in (0, 1):
                c = I.copy()
                c[:, o[0]] -= d1
                c[:, o[1]] -= d2
                ok = np.all((c >= 0) & (c < n - 1), axis=1)
                cid = (c[ok, 0] * (n[1] - 1) + c[ok, 1]) * (n[2] - 1) + c[ok, 2]
                cell_ids.append(cid)
                cell_pts.append(pt[ok])
        edges.append((ax, I, av < 0))
    cid = np.concatenate(cell_ids)
    cpt = np.concatenate(cell_pts)
    uid, inv = np.unique(cid, return_inverse=True)
    cnt = np.bincount(inv)
    V = np.stack([np.bincount(inv, weights=cpt[:, q]) / cnt for q in range(3)], axis=1)
    V = G.lo + V * G.h
    quads = []
    for ax, I, inside_low in edges:
        o = [q for q in range(3) if q != ax]
        ok = np.all((I[:, o] >= 1) & (I[:, o] < (n[o] - 1)), axis=1)
        I2 = I[ok]
        inl = inside_low[ok]
        corners = []
        for d1, d2 in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = I2.copy()
            c[:, o[0]] -= d1
            c[:, o[1]] -= d2
            corners.append(np.searchsorted(uid, (c[:, 0] * (n[1] - 1) + c[:, 1]) * (n[2] - 1) + c[:, 2]))
        q = np.stack(corners, axis=1)
        q[~inl] = q[~inl][:, ::-1]
        quads.append(q)
    return V, np.concatenate(quads)


def field_mesh(name, F, G, smooth=2):
    V, Q = surface_nets(F, G)
    me = bpy.data.meshes.new(name)
    me.from_pydata(V.tolist(), [], Q.tolist())
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(me)
    bm.free()
    return ob


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def activate(ob):
    for o in bpy.context.scene.objects:
        if o is not None:
            o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def decimate(ob, target, weights=None, factor=6.0, sym=True):
    """Collapse-decimate to about `target` triangles; weights (per vertex 0..1) keep detail where high."""
    t0 = tris(ob)
    if t0 <= target:
        return
    activate(ob)
    md = ob.modifiers.new("dec", "DECIMATE")
    md.decimate_type = "COLLAPSE"
    md.ratio = target / t0
    md.use_collapse_triangulate = True
    if sym:
        md.use_symmetry = True
        md.symmetry_axis = "X"
    if weights is not None:
        vg = ob.vertex_groups.new(name="_detail")
        for i, w in enumerate(weights):
            if w > 0:
                vg.add([i], float(w), "REPLACE")
        md.vertex_group = "_detail"
        md.vertex_group_factor = factor
    bpy.ops.object.modifier_apply(modifier=md.name)
    if weights is not None:
        ob.vertex_groups.remove(ob.vertex_groups["_detail"])
    # a second pass if the weighted pass stopped short
    if tris(ob) > target * 1.08:
        md = ob.modifiers.new("dec2", "DECIMATE")
        md.ratio = target / tris(ob)
        md.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=md.name)


def keep_faces(ob, keep):
    """Delete the faces whose flag in `keep` (per polygon) is False, and loose verts."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    dead = [f for f in bm.faces if not keep[f.index]]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def face_centers(ob):
    me = ob.data
    c = np.zeros(len(me.polygons) * 3)
    me.polygons.foreach_get("center", c)
    return c.reshape(-1, 3)


def vert_co(ob):
    me = ob.data
    c = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", c)
    return c.reshape(-1, 3)


def shade_smooth(ob):
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()


# ============================================================================================ materials

MAT_COL = {
    "skin": "#c08a64", "hair": "#1d1712", "top": "#3c3d41", "legs": "#2c3b56", "shoes": "#e6e6e3",
    "accessory": "#2a2a2c", "gloves": "#3a3430", "sole_dark": "#1e1e1f", "eye_white": "#e8e4dc", "eye_iris": "#2a1a10", "sole": "#d9d7d2",
    "reflective": "#c9ccc8", "fur": "#cdbfa8", "metal": "#8a8d90", "lips": "#9a5a4c",
}
_mats = {}


def _lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(key, col=None):
    if key in _mats and col is None:
        return _mats[key]
    m = bpy.data.materials.get(key) or bpy.data.materials.new(key)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*_lin(col or MAT_COL.get(key, "#bbbbbb")), 1.0)
    b.inputs["Roughness"].default_value = {"skin": 0.55, "eye_white": 0.25, "eye_iris": 0.2, "hair": 0.6,
                                           "reflective": 0.35, "metal": 0.35, "lips": 0.5}.get(key, 0.85)
    _mats[key] = m
    return m


def set_mats(ob, names_per_face):
    """Give ob one slot per distinct name and set every face's slot."""
    me = ob.data
    me.materials.clear()
    names = sorted(set(names_per_face), key=lambda s: list(MAT_COL).index(s) if s in MAT_COL else 99)
    for nme in names:
        me.materials.append(mat(nme))
    idx = {n: i for i, n in enumerate(names)}
    me.polygons.foreach_set("material_index", [idx[n] for n in names_per_face])
    me.update()


# ============================================================================================ skeleton

A_POSE = 35.0  # degrees of the arms from vertical in the rest pose
UPPER_ARM = 0.29
FOREARM = 0.255


def _arm_points():
    s = Vector((0.18, 0.01, 1.415))
    d1 = Vector((math.sin(math.radians(A_POSE)), 0, -math.cos(math.radians(A_POSE))))
    e = s + d1 * UPPER_ARM
    d2 = Vector((math.sin(math.radians(A_POSE + 2)), -0.07, -math.cos(math.radians(A_POSE + 2)))).normalized()
    w = e + d2 * FOREARM
    return s, e, w, d1, d2


SH, EL, WR, D1, D2 = _arm_points()


def _finger_dir():
    """Rest direction of the (left) mitten fingers: the hand direction bent 18 degrees toward the palm."""
    a = D2.copy()
    n0 = Vector((-1, 0, 0))
    n = (n0 - a * n0.dot(a)).normalized()
    t = -a.cross(n)
    if t.y > 0:
        t = -t
    return (Matrix.Rotation(math.radians(18), 3, t) @ a).normalized()


FA = _finger_dir()
KNUCKLE = WR + D2 * 0.085

# bone: (head, tail, parent); left side only, right side mirrored. Names follow Godot's SkeletonProfileHumanoid
# (LeftFingers / RightFingers are extra: one curl bone for the four mitten fingers).
BONES = [
    ("Hips", (0, 0, 0.95), (0, 0, 1.05), None),
    ("Spine", (0, 0, 1.05), (0, 0.005, 1.19), "Hips"),
    ("Chest", (0, 0.005, 1.19), (0, 0.01, 1.43), "Spine"),
    ("Neck", (0, 0.012, 1.45), (0, 0.0, 1.57), "Chest"),
    ("Head", (0, 0.0, 1.57), (0, 0.0, 1.775), "Neck"),
    ("LeftShoulder", (0.03, 0.01, 1.42), tuple(SH), "Chest"),
    ("LeftUpperArm", tuple(SH), tuple(EL), "LeftShoulder"),
    ("LeftLowerArm", tuple(EL), tuple(WR), "LeftUpperArm"),
    ("LeftHand", tuple(WR), tuple(KNUCKLE), "LeftLowerArm"),
    ("LeftFingers", tuple(KNUCKLE), tuple(KNUCKLE + FA * 0.085), "LeftHand"),
    ("LeftUpperLeg", (0.09, 0, 0.93), (0.095, 0, 0.505), "Hips"),
    ("LeftLowerLeg", (0.095, 0, 0.505), (0.10, 0, 0.09), "LeftUpperLeg"),
    ("LeftFoot", (0.10, 0, 0.09), (0.10, -0.12, 0.028), "LeftLowerLeg"),
    ("LeftToes", (0.10, -0.12, 0.028), (0.10, -0.19, 0.024), "LeftFoot"),
]


def all_bones():
    out = []
    for n, h, t, p in BONES:
        out.append((n, h, t, p))
        if n.startswith("Left"):
            out.append((swap_side(n), (-h[0], h[1], h[2]), (-t[0], t[1], t[2]), swap_side(p)))
    return out


BONE_NAMES = [b[0] for b in all_bones()]
BONE_REST = {b[0]: (Vector(b[1]), Vector(b[2]), b[3]) for b in all_bones()}


def make_armature(name="Armature"):
    ad = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, ad)
    bpy.context.scene.collection.objects.link(ob)
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, h, t, p in all_bones():
        b = ad.edit_bones.new(n)
        b.head = h
        b.tail = t
        b.roll = 0.0
        if p:
            b.parent = eb[p]
            b.use_connect = (Vector(h) - eb[p].tail).length < 1e-5
        eb[n] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.show_in_front = True
    return ob


def hand_frame(side=1):
    """(along, palm normal toward the body, thumb direction) for the left (side=1) or right hand."""
    a = D2.copy()
    if side < 0:
        a.x = -a.x
    n0 = Vector((-side, 0, 0))
    n = (n0 - a * n0.dot(a)).normalized()
    t = a.cross(n) * (-side)
    if t.y > 0:
        t = -t
    return a, n, t


# ============================================================================================ body

def body_prims(sex="M", detail=False):
    """Primitive list of the body (both sides). sex 'M' or 'F'; 'E' = the envelope used to fit clothes
    (male frame with female hips and a reduced bust, so one set of clothes fits both bodies)."""
    F = sex == "F"
    E = sex == "E"
    P = []

    def add(p, mirror=False):
        P.append(p)
        if mirror:
            P.append(mirror_prim(p))

    sw = 0.93 if F else 1.0     # shoulder / chest width
    hw = 1.04 if F else (1.06 if E else 1.0)  # hip width
    lw = 0.9 if F else 1.0      # limb thickness
    # --- pelvis, belly, back
    add(Ell((0, 0.012, 0.955), (0.158 * hw, 0.105, 0.115), bones="Hips", k=0.02))
    add(Ell((0.072 * hw, 0.055, 0.9), (0.08 * hw, 0.07, 0.085), bones="Hips", k=0.04), True)
    add(Ell((0, -0.005, 1.075), (0.138 * (0.9 if F else 1.0), 0.092, 0.1), bones="Spine", k=0.05))
    add(Ell((0, -0.035, 1.03), (0.115, 0.07, 0.085), bones={"Spine": 0.6, "Hips": 0.4}, k=0.04))
    add(Ell((0, 0.008, 1.265), (0.155 * sw, 0.103, 0.165), bones="Chest", k=0.05))
    add(Ell((0, 0.035, 1.31), (0.165 * sw, 0.075, 0.12), bones="Chest", k=0.04))
    if F or E:
        s = 0.55 if E else 1.0
        add(Ell((0.058, -0.068, 1.285), (0.062 * s, 0.052 * s, 0.058 * s), rot=Euler((0.3, 0, 0.25)), bones="Chest", k=0.03), True)
    else:
        add(Ell((0.068, -0.052, 1.315), (0.075, 0.045, 0.062), bones="Chest", k=0.03), True)
    # --- shoulders: trapezius slope and the shoulder mass
    add(Cone((0, 0.025, 1.47), (0.15 * sw, 0.02, 1.425), 0.045 * sw, 0.04, bones={"Chest": 0.5, "LeftShoulder": 0.5}, k=0.04), True)
    add(Cone((0.02, 0.01, 1.41), (0.165 * sw, 0.01, 1.415), 0.055, 0.05, bones={"Chest": 0.4, "LeftShoulder": 0.6}, k=0.04), True)
    dl = SH + D1 * 0.03
    add(Ell(tuple(dl + Vector((0.012, 0, 0.0))), (0.052 * lw, 0.058 * lw, 0.075), rot=Euler((0, math.radians(-A_POSE), 0)),
            bones={"LeftUpperArm": 0.75, "LeftShoulder": 0.25}, k=0.03), True)
    # --- arms
    add(Cone(tuple(SH + D1 * 0.04), tuple(EL), 0.046 * lw, 0.036 * lw, bones="LeftUpperArm", k=0.02), True)
    add(Ell(tuple(SH + D1 * 0.15 + Vector((0, -0.018, 0))), (0.033 * lw, 0.035 * lw, 0.07), rot=Euler((0, math.radians(-A_POSE), 0)),
            bones="LeftUpperArm", k=0.02), True)
    add(Cone(tuple(EL), tuple(WR), 0.037 * lw, 0.025 * lw, bones="LeftLowerArm", k=0.015), True)
    add(Ell(tuple(EL + D2 * 0.06 + Vector((0, -0.006, 0))), (0.038 * lw, 0.034 * lw, 0.065), rot=Euler((0, math.radians(-A_POSE - 2), 0)),
            bones="LeftLowerArm", k=0.02), True)
    # --- hands (palm, mitten fingers, thumb)
    a, n, t = hand_frame(1)
    hs = 0.93 if F else 1.0
    R = Matrix((t, a, n)).transposed()   # local x = thumb side, y = along the hand, z = toward the body
    pc = WR + a * 0.045 * hs
    add(RBox(tuple(pc), (0.04 * hs, 0.045 * hs, 0.014 * hs), rot=R, rad=0.012, bones="LeftHand", k=0.012), True)
    fr = Matrix.Rotation(math.radians(18), 3, t) @ R
    fa = (Matrix.Rotation(math.radians(18), 3, t) @ a)
    fc = WR + a * 0.09 * hs + fa * 0.04 * hs + n * 0.004
    add(RBox(tuple(fc), (0.036 * hs, 0.044 * hs, 0.011 * hs), rot=fr, rad=0.009, bones="LeftFingers", k=0.008), True)
    t0 = WR + a * 0.025 * hs + t * 0.028 * hs + n * 0.008
    t1 = WR + a * 0.085 * hs + t * 0.05 * hs + n * 0.024
    add(Cone(tuple(t0), tuple(t1), 0.0135 * hs, 0.0095 * hs, bones="LeftHand", k=0.01), True)
    # --- neck and head
    nk = 0.86 if F else 1.0
    add(Cone((0, 0.02, 1.43), (0, 0.004, 1.59), 0.058 * nk, 0.05 * nk, bones="Neck", k=0.03))
    fs = 0.95 if F else 1.0  # face scale
    ex = 0.032 * fs
    add(Ell((0, 0.014, 1.68), (0.077 * fs, 0.098 * fs, 0.096), bones="Head", k=0.02))          # cranium
    add(Ell((0, -0.027, 1.612), (0.059 * fs, 0.061 * fs, 0.066), bones="Head", k=0.045))       # lower face
    jw = 0.86 if F else 1.0
    add(Ell((0, -0.068, 1.563), (0.024 * jw, 0.02, 0.018), bones="Head", k=0.02))             # chin
    add(Ell((0.051 * fs, -0.004, 1.588), (0.017 * jw, 0.03, 0.022 * jw), bones="Head", k=0.025), True)   # jaw angle
    add(Ell((0.045 * fs, -0.056, 1.645), (0.018, 0.015, 0.011), bones="Head", k=0.03), True)             # cheekbone
    br = 0.5 if F else 1.0
    add(Ell((0.028 * fs, -0.071, 1.687), (0.022, 0.004 + 0.004 * br, 0.0065), bones="Head", k=0.02), True)  # brow ridge
    add(Ell((ex, -0.083, 1.6635), (0.0145, 0.010, 0.0085), bones="Head", k=0.004, sub=True), True)        # eye socket
    add(Ell((ex, -0.0735, 1.6715), (0.0150, 0.0068, 0.0052), bones="Head", k=0.004), True)                # upper lid
    add(Ell((ex, -0.0728, 1.6545), (0.0142, 0.0066, 0.0032), bones="Head", k=0.004), True)                # lower lid
    ns = 0.88 if F else 1.0
    add(Cone((0, -0.082, 1.676), (0, -0.0985 * (0.985 if F else 1.0), 1.628), 0.0068 * ns, 0.0098 * ns, bones="Head", k=0.008))
    add(Ell((0, -0.0985, 1.6215), (0.0105 * ns, 0.0095, 0.0088), bones="Head", k=0.006))     # nose tip
    add(Ell((0.0118 * ns, -0.0905, 1.6195), (0.0072 * ns, 0.007, 0.0062), bones="Head", k=0.006), True)  # nostril wings
    add(Cone((-0.0185, -0.0855, 1.5965), (0.0185, -0.0855, 1.5965), 0.0048, bones="Head", k=0.009, tag="lips"))
    add(Cone((-0.0165, -0.0825, 1.5845), (0.0165, -0.0825, 1.5845), 0.0056, bones="Head", k=0.009, tag="lips"))
    add(Ell((0.0, -0.0925, 1.5905), (0.019, 0.004, 0.0015), bones="Head", k=0.002, sub=True))
    add(Ell((0.077 * fs, 0.012, 1.657), (0.0075, 0.019, 0.028), rot=Euler((0, 0, math.radians(-12))), bones="Head", k=0.006), True)
    # --- legs
    th = 1.05 if (F or E) else 1.0
    add(Cone((0.09, 0.0, 0.93), (0.095, 0.0, 0.505), 0.083 * th, 0.052, bones="LeftUpperLeg", k=0.03), True)
    add(Ell((0.098, -0.022, 0.74), (0.064 * th, 0.065, 0.14), bones="LeftUpperLeg", k=0.03), True)
    add(Ell((0.094, 0.028, 0.76), (0.058 * th, 0.058, 0.13), bones="LeftUpperLeg", k=0.03), True)
    add(Ell((0.13 * hw, 0.005, 0.875), (0.055, 0.075, 0.075), bones={"LeftUpperLeg": 0.6, "Hips": 0.4}, k=0.04), True)
    add(Ell((0.095, -0.016, 0.505), (0.045, 0.045, 0.05), bones={"LeftLowerLeg": 0.6, "LeftUpperLeg": 0.4}, k=0.025), True)
    add(Cone((0.095, 0.0, 0.49), (0.10, 0.003, 0.11), 0.047 * lw, 0.03, bones="LeftLowerLeg", k=0.02), True)
    add(Ell((0.098, 0.026, 0.36), (0.048 * lw, 0.05 * lw, 0.105), bones="LeftLowerLeg", k=0.03), True)
    add(Ell((0.10, 0.008, 0.095), (0.034, 0.036, 0.034), bones={"LeftLowerLeg": 0.4, "LeftFoot": 0.6}, k=0.02), True)
    # --- feet (sole at z = 0.02: shoes add their own sole underneath)
    add(RBox((0.10, -0.035, 0.055), (0.04, 0.085, 0.035), rad=0.025, bones="LeftFoot", k=0.025), True)
    add(Ell((0.10, -0.13, 0.042), (0.045, 0.065, 0.022), bones="LeftToes", k=0.02), True)
    add(Ell((0.10, 0.03, 0.05), (0.034, 0.035, 0.03), bones="LeftFoot", k=0.02), True)
    return P


EYE_L = (0.032, -0.067, 1.6635)


EYE_R = 0.0112


def eye_centres(sex="M"):
    return [Vector((EYE_L[0] * side * (0.95 if sex == "F" else 1.0), EYE_L[1] + 0.0015, EYE_L[2])) for side in (1, -1)]


def add_eyes(ob, sex="M", segs=12, rings=10):
    """Front halves of the eyeballs (the iris and pupil are painted in the texture). Returns material names per
    face (existing faces keep theirs, eyes are 'eye_white')."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    names = [ob.data.materials[p.material_index].name.split(".")[0] if len(ob.data.materials) else "skin" for p in ob.data.polygons]
    new_names = []
    for c in eye_centres(sex):
        g = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=EYE_R)
        R = Matrix.Rotation(math.radians(90), 3, "X")   # poles front / back
        for v in g["verts"]:
            v.co = R @ v.co + c
        back = [v for v in g["verts"] if v.co.y > c.y + 0.0025]
        bmesh.ops.delete(bm, geom=back, context="VERTS")
        nv = [v for v in bm.verts if (v.co - c).length < EYE_R * 1.01 and abs((v.co - c).length - EYE_R) < 1e-5]
        nf = len({f for v in nv for f in v.link_faces})
        new_names += [None] * nf
    bm.to_mesh(ob.data)
    bm.free()
    # faces after to_mesh: old faces first (deleting verts of the new spheres does not touch old faces)
    k = len(names)
    return names + ["eye_white"] * (len(ob.data.polygons) - k)


# ============================================================================================ skin weights

SIDE_BONE = lambda b: 1 if b.startswith("Left") else (-1 if b.startswith("Right") else 0)


def weights_for(P, prims, sigma=0.014, maxb=4, force=None):
    """Per point {bone: weight} from distance to each primitive's surface."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    useful = [p for p in prims if p.bones and not p.sub]
    D = np.stack([p.d(x, y, z) for p in useful], axis=1)
    dmin = D.min(axis=1, keepdims=True)
    W = np.exp(-(D - dmin) / sigma)
    bones = BONE_NAMES
    bi = {b: i for i, b in enumerate(bones)}
    acc = np.zeros((len(P), len(bones)))
    for j, p in enumerate(useful):
        for b, s in p.bones.items():
            acc[:, bi[b]] += W[:, j] * s
    # never let a point take weight from the other side of the body
    for b, i in bi.items():
        sd = SIDE_BONE(b)
        if sd:
            acc[:, i] *= np.clip((x * sd + 0.012) / 0.024, 0, 1)
    if force:
        for b, w in force.items():
            acc[:, bi[b]] = w
    out = []
    order = np.argsort(-acc, axis=1)[:, :maxb]
    for r in range(len(P)):
        ids = order[r]
        ws = acc[r, ids]
        ws = np.where(ws > ws.sum() * 0.03, ws, 0)
        s = ws.sum()
        out.append({bones[i]: float(w / s) for i, w in zip(ids, ws) if w > 0})
    return out


def skin(ob, arm, wts):
    for b in BONE_NAMES:
        if b not in ob.vertex_groups:
            ob.vertex_groups.new(name=b)
    groups = {g.name: g for g in ob.vertex_groups}
    for i, wd in enumerate(wts):
        for b, w in wd.items():
            groups[b].add([i], w, "REPLACE")
    md = ob.modifiers.new("Armature", "ARMATURE")
    md.object = arm
    ob.parent = arm


def dominant(wts):
    return [max(w, key=w.get) if w else "Hips" for w in wts]


REGION_OF = {"Head": "head", "Neck": "head", "Spine": "torso", "Chest": "torso", "Hips": "legs"}


def region_of_bone(b):
    if b in REGION_OF:
        return REGION_OF[b]
    s = b.replace("Left", "").replace("Right", "")
    return {"Shoulder": "torso", "UpperArm": "arms", "LowerArm": "arms", "Hand": "hands", "Fingers": "hands", "UpperLeg": "legs",
            "LowerLeg": "legs", "Foot": "feet", "Toes": "feet"}[s]


# ============================================================================================ posing

def qa(axis, deg):
    return Quaternion(Vector(axis).normalized(), math.radians(deg))


Q1 = Quaternion()


def rest_dir(b):
    h, t, _ = BONE_REST[b]
    return (t - h).normalized()


def arm_local(side, fwd=0.0, add=25.0, twist=0.0):
    """Upper arm delta: adduct from the A-pose toward the body, then swing forward (deg)."""
    s = 1 if side == "Left" else -1
    return qa((1, 0, 0), -fwd) @ qa((0, 1, 0), s * add) @ qa(rest_dir(side + "UpperArm"), twist * s)


def bend_axis(b):
    d = rest_dir(b)
    ax = d.cross(Vector((0, -1, 0)))
    return ax.normalized()


def curl_axis(side):
    """Axis that curls the mitten fingers toward the palm by a positive angle."""
    s = 1 if side == "Left" else -1
    a, n, t = hand_frame(s)
    return rest_dir(side + "Fingers").cross(n).normalized()


def frame_rot(r_dir, r_pole, n_dir, n_pole):
    """Rotation taking the rest (direction, pole) pair onto the new pair."""
    def basis(d, p):
        d = d.normalized()
        p = (p - d * p.dot(d)).normalized()
        return Matrix((d, p, d.cross(p))).transposed()
    return (basis(n_dir, n_pole) @ basis(r_dir, r_pole).transposed()).to_quaternion()


def leg_ik(side, hip_world, ankle, pole, hipsW):
    """World deltas of upper and lower leg putting the ankle at `ankle` with the knee toward `pole`."""
    up = side + "UpperLeg"
    lo = side + "LowerLeg"
    h0, k0, _ = BONE_REST[up]
    _, a0, _ = BONE_REST[lo]
    L1 = (k0 - h0).length
    L2 = (a0 - k0).length
    v = ankle - hip_world
    D = min(max(v.length, 0.15), L1 + L2 - 0.002)
    vd = v.normalized()
    ca = (L1 * L1 + D * D - L2 * L2) / (2 * L1 * D)
    al = math.acos(max(-1, min(1, ca)))
    pp = (pole - vd * pole.dot(vd))
    if pp.length < 1e-6:
        pp = Vector((0, -1, 0))
    pp.normalize()
    kdir = vd * math.cos(al) + pp * math.sin(al)
    knee = hip_world + kdir * L1
    sdir = (hip_world + vd * D - knee).normalized()
    rest_pole = Vector((0, -1, 0))
    W_up = frame_rot((k0 - h0), rest_pole, kdir, pole)
    W_lo = frame_rot((a0 - k0), rest_pole, sdir, pole)
    return W_up, W_lo


def pose_from_params(p):
    """Local (bone-rest-axes) deltas and the Hips offset from a parameter dict (see DEFAULT)."""
    g = lambda k: p.get(k, DEFAULT.get(k, 0.0))
    L = {}
    hipsW = qa((0, 0, 1), g("yaw")) @ qa((1, 0, 0), g("pitch")) @ qa((0, 1, 0), g("roll"))
    L["Hips"] = hipsW
    tw = g("tw")
    L["Spine"] = qa((1, 0, 0), g("sp")) @ qa((0, 0, 1), tw * 0.5) @ qa((0, 1, 0), g("side") * 0.5)
    L["Chest"] = qa((1, 0, 0), g("ch")) @ qa((0, 0, 1), tw * 0.5) @ qa((0, 1, 0), g("side") * 0.5)
    L["Neck"] = qa((1, 0, 0), g("nk")) @ qa((0, 0, 1), g("hyaw") * 0.4)
    L["Head"] = qa((1, 0, 0), g("hd")) @ qa((0, 0, 1), g("hyaw") * 0.6) @ qa((0, 1, 0), g("hroll"))
    for side, s in (("Left", 1), ("Right", -1)):
        c = side[0]
        L[side + "Shoulder"] = qa((0, 1, 0), -s * g(c + "shr")) @ qa((0, 0, 1), s * g(c + "pro"))
        L[side + "UpperArm"] = arm_local(side, g(c + "af"), g(c + "aa"), g(c + "at"))
        L[side + "LowerArm"] = qa(bend_axis(side + "LowerArm"), g(c + "ae"))
        L[side + "Hand"] = qa(bend_axis(side + "Hand"), g(c + "hf")) @ qa(rest_dir(side + "Hand"), s * g(c + "ht"))
        L[side + "Fingers"] = qa(curl_axis(side), g(c + "fc"))
    # legs by IK, in world space
    off = Vector((g("hx"), g("hy"), g("hz")))
    hh = BONE_REST["Hips"][0]
    for side, s in (("Left", 1), ("Right", -1)):
        c = side[0]
        hip_rest = BONE_REST[side + "UpperLeg"][0]
        hip_w = hh + off + hipsW @ (hip_rest - hh)
        ank = Vector((g(c + "x"), g(c + "y"), g(c + "z")))
        fy = g(c + "fyaw")
        e = math.radians(g(c + "kn"))
        pole = qa((0, 0, 1), fy) @ Vector((0, -math.cos(e), math.sin(e)))
        W_up, W_lo = leg_ik(side, hip_w, ank, pole, hipsW)
        W_ft = qa((0, 0, 1), fy) @ qa((1, 0, 0), -g(c + "fp"))
        W_to = W_ft @ qa((1, 0, 0), -g(c + "tp"))
        L[side + "UpperLeg"] = hipsW.inverted() @ W_up
        L[side + "LowerLeg"] = W_up.inverted() @ W_lo
        L[side + "Foot"] = W_lo.inverted() @ W_ft
        L[side + "Toes"] = W_ft.inverted() @ W_to
    return L, off


DEFAULT = {
    "hx": 0.0, "hy": 0.0, "hz": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0,
    "sp": 0.0, "ch": 0.0, "nk": 0.0, "hd": 0.0, "tw": 0.0, "side": 0.0, "hyaw": 0.0, "hroll": 0.0,
    "Lx": 0.10, "Ly": 0.0, "Lz": 0.09, "Lfp": 0.0, "Ltp": 0.0, "Lfyaw": 0.0, "Lkn": 0.0,
    "Rx": -0.10, "Ry": 0.0, "Rz": 0.09, "Rfp": 0.0, "Rtp": 0.0, "Rfyaw": 0.0, "Rkn": 0.0,
    "Laf": 4.0, "Laa": 27.0, "Lat": 0.0, "Lae": 14.0, "Lhf": 4.0, "Lht": 0.0, "Lshr": 0.0, "Lpro": 0.0, "Lfc": 15.0,
    "Raf": 4.0, "Raa": 27.0, "Rat": 0.0, "Rae": 14.0, "Rhf": 4.0, "Rht": 0.0, "Rshr": 0.0, "Rpro": 0.0, "Rfc": 15.0,
}


def apply_pose(arm, L, off):
    for b in BONE_NAMES:
        pb = arm.pose.bones[b]
        pb.rotation_mode = "QUATERNION"
        Rr = arm.data.bones[b].matrix_local.to_quaternion()
        pb.rotation_quaternion = Rr.inverted() @ L.get(b, Q1) @ Rr
        if b == "Hips":
            pb.location = Rr.inverted() @ off
        else:
            pb.location = (0, 0, 0)


def key_pose(arm, frame, L, off, prev=None):
    for b in BONE_NAMES:
        pb = arm.pose.bones[b]
        Rr = arm.data.bones[b].matrix_local.to_quaternion()
        q = Rr.inverted() @ L.get(b, Q1) @ Rr
        if prev is not None and b in prev and prev[b].dot(q) < 0:
            q.negate()
        if prev is not None:
            prev[b] = q.copy()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=b)
        if b == "Hips":
            pb.location = Rr.inverted() @ off
            pb.keyframe_insert("location", frame=frame, group=b)


def interp_params(keys, t):
    """keys: list of (time, params) (params inherit from the previous key); eased between keys."""
    full = []
    cur = dict(DEFAULT)
    for tk, pk in keys:
        cur = dict(cur)
        cur.update(pk)
        full.append((tk, cur))
    if t <= full[0][0]:
        return dict(full[0][1])
    for (t0, a), (t1, b) in zip(full, full[1:]):
        if t <= t1:
            u = (t - t0) / max(t1 - t0, 1e-6)
            u = u * u * (3 - 2 * u)
            return {k: a[k] + (b[k] - a[k]) * u for k in a}
    return dict(full[-1][1])
