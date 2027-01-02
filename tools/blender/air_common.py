# Shared shapes for the aircraft (tools/blender/air_aircraft.py) and Rochester Airport (air_buildings.py).
#
# Coordinates given to these functions are (x, f, z): x to the aircraft's LEFT (game +x), f forward (game +z), z up.
# Blender's -y is the game's +z, so f = -y; P() does the turn. Material names are keys read by the game
# (scripts/aircraft_model.gd, scripts/airfield.gd): paint_a / paint_b / paint_c change with the colour scheme,
# "#rrggbb" is a plain colour.
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")

PREVIEW = {"paint_a": "#eceae2", "paint_b": "#1f4f8f", "paint_c": "#c8202a", "glass": "#8fb0c0", "glass_far": "#26333d",
           "rubber": "#1a1a1c", "metal": "#a9adb2", "lamp_red": "#ff2010", "lamp_green": "#10d040", "lamp_white": "#fff6e0",
           "lamp_beacon": "#ff3010", "blur": "#9a9a9a", "wire": "#8a8f92", "sock": "#e8641e", "glow": "#fff0c8",
           "clad_a": "#c9ccce", "clad_b": "#2c4f8c", "roofsheet": "#8f969b", "brick": "#8a4a36", "render": "#ecebe4",
           "conc": "#b9b5aa", "felt": "#4a4d50", "timber": "#5c4a3a", "window": "#26313a", "board_y": "#f0c020", "board_k": "#17181a",
           "rooflight": "#dfe6e6"}
_mats = {}


def P(x, f, z):
    return Vector((x, -f, z))


def _lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mat(key):
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*_lin(PREVIEW.get(key, key if key.startswith("#") else "#c040c0")), 1.0)
    b.inputs["Roughness"].default_value = 0.35 if key.startswith("paint") else 0.7
    if key == "glass":
        b.inputs["Alpha"].default_value = 0.28
        b.inputs["Roughness"].default_value = 0.05
    if key == "blur":
        b.inputs["Alpha"].default_value = 0.15
    if key == "wire":
        b.inputs["Alpha"].default_value = 0.4
    if key == "metal":
        b.inputs["Metallic"].default_value = 0.8
    _mats[key] = m
    return m


def reset():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    _mats.clear()


class Part:
    """Faces gathered under material keys, made into one object with its own origin."""

    def __init__(self, name, origin=(0, 0, 0), xdir=None, zdir=None):
        self.name = name
        self.bm = bmesh.new()
        self.keys = []
        self.origin = P(*origin)
        x = Vector((1, 0, 0)) if xdir is None else P(*xdir).normalized()
        z = Vector((0, 0, 1)) if zdir is None else P(*zdir).normalized()
        if zdir is None:
            y = z.cross(x).normalized()
            z = x.cross(y).normalized()
        else:
            y = z.cross(x).normalized()
            x = y.cross(z).normalized()
        self.frame = Matrix((x, y, z)).transposed().to_4x4()
        self.frame.translation = self.origin

    def slot(self, key):
        if key not in self.keys:
            self.keys.append(key)
        return self.keys.index(key)

    def add(self, pts, faces, keys, recalc=True):
        """pts: (x, f, z) or Vectors already in Blender space; keys: one key or one a face (None leaves it out)."""
        vs = [self.bm.verts.new(p if isinstance(p, Vector) else P(*p)) for p in pts]
        made = []
        for i, f in enumerate(faces):
            k = keys if isinstance(keys, str) else keys[i]
            if k is None:
                continue
            ring = []
            for j in f:
                if not ring or (vs[j].co - ring[-1].co).length > 1e-6:
                    ring.append(vs[j])
            if len(ring) > 2 and (ring[0].co - ring[-1].co).length <= 1e-6:
                ring.pop()
            if len(set(ring)) < 3:
                continue
            try:
                fc = self.bm.faces.new(ring)
            except ValueError:
                continue
            fc.material_index = self.slot(k)
            made.append(fc)
        if recalc and made:
            bmesh.ops.recalc_face_normals(self.bm, faces=made)
        return made

    # ---- shapes ----
    def box(self, key, cx, cf, z0, sx, sf, sz, yaw=0.0, tilt=0.0):
        """tilt: about x at the box's bottom, positive leans the top backwards."""
        pts = []
        for dz in (0.0, sz):
            for dx, df in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                x, f, z = dx * sx / 2, df * sf / 2, dz
                f, z = f * math.cos(tilt) - z * math.sin(tilt), f * math.sin(tilt) + z * math.cos(tilt)
                x, f = x * math.cos(yaw) - f * math.sin(yaw), x * math.sin(yaw) + f * math.cos(yaw)
                pts.append((cx + x, cf + f, z0 + z))
        return self.add(pts, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], key)

    def lathe(self, key, at, axis, prof, n=12, cap=True, squash=1.0, up=None):
        """prof: (distance along the axis, radius) from `at`; squash flattens it across `up` (streamlined struts)."""
        a = P(*at)
        d = P(*axis).normalized()
        u = Vector((0, 0, 1)) if up is None else P(*up).normalized()
        s = d.cross(u)
        if s.length < 1e-3:
            u = Vector((0, 1, 0))
            s = d.cross(u)
        s.normalize()
        u = s.cross(d).normalized()
        pts, faces, keys = [], [], []
        for t, r in prof:
            for j in range(n):
                an = 2 * math.pi * j / n
                pts.append(a + d * t + s * math.cos(an) * r + u * math.sin(an) * r * squash)
        for i in range(len(prof) - 1):
            for j in range(n):
                k = (j + 1) % n
                faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
                keys.append(key if isinstance(key, str) else key[i])
        if cap:
            kk = key if isinstance(key, str) else key[0]
            if prof[0][1] > 1e-3:
                faces.append(tuple(range(n)))
                keys.append(kk)
            if prof[-1][1] > 1e-3:
                faces.append(tuple(range((len(prof) - 1) * n, len(prof) * n)))
                keys.append(kk if isinstance(key, str) else key[-1])
        return self.add(pts, faces, keys)

    def tube(self, key, a, b, r, n=8, r2=None, squash=1.0, up=None):
        d = Vector(b) - Vector(a)
        return self.lathe(key, a, d, [(0.0, r), (d.length, r if r2 is None else r2)], n, True, squash, up)

    def loft(self, secs, angles, keyfn, caps=("", ""), arc=False):
        """secs: (f, half width, z bottom, z top, roundness [, x offset]); angles in degrees, -90 is the keel, going round."""
        n = len(angles)
        pts = []
        for s in secs:
            f, hw, zb, zt, e = s[:5]
            x0 = s[5] if len(s) > 5 else 0.0
            zm, hh = (zb + zt) / 2, (zt - zb) / 2
            for an in angles:
                c, d = math.cos(math.radians(an)), math.sin(math.radians(an))
                pts.append((x0 + hw * math.copysign(abs(c) ** (2 / e), c), f, zm + hh * math.copysign(abs(d) ** (2 / e), d)))
        faces, keys = [], []
        for i in range(len(secs) - 1):
            for j in range(n - 1 if arc else n):
                k = (j + 1) % n
                faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
                keys.append(keyfn(i, j))
        for cap, i in ((caps[0], 0), (caps[1], len(secs) - 1)):
            if cap:
                faces.append(tuple(range(i * n, i * n + n)))
                keys.append(cap)
        return self.add(pts, faces, keys)

    def foil(self, key, st, c0, c1, m, side=1, vertical=False, tipkey=None):
        """A piece of wing between chord shares c0 and c1. st: stations (span, f of the leading edge, z, chord, thickness).
        vertical: span is height (fins), z is then the sideways place."""
        def sec(s):
            y, fle, z, ch, th = s
            cs = [c0 + (c1 - c0) * (0.5 - 0.5 * math.cos(math.pi * i / m)) for i in range(m + 1)]
            up, lo = [], []
            for c in cs:
                t = 5 * th * (0.2969 * math.sqrt(c) - 0.126 * c - 0.3516 * c * c + 0.2843 * c ** 3 - 0.1036 * c ** 4)
                cam = 0.0 if vertical else 0.02 * 4 * c * (1 - c)
                up.append((c, cam + t))
                lo.append((c, cam - t))
            ring = up + lo[::-1]
            if vertical:
                return [(z + v * ch, fle - c * ch, y) for c, v in ring]
            return [(side * y, fle - c * ch, z + v * ch) for c, v in ring]
        n = 2 * (m + 1)
        pts = []
        for s in st:
            pts += sec(s)
        faces, keys = [], []
        for i in range(len(st) - 1):
            for j in range(n):
                k = (j + 1) % n
                faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
                keys.append(tipkey if tipkey and i >= len(st) - 3 else key)
        faces += [tuple(range(n)), tuple(range((len(st) - 1) * n, len(st) * n))]
        keys += [key, tipkey or key]
        return self.add(pts, faces, keys)

    def make(self, sharp=35.0):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0004)
        self.bm.transform(self.frame.inverted())
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])
        self.bm.to_mesh(me)
        self.bm.free()
        for k in self.keys:
            me.materials.append(mat(k))
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(sharp))
        ob = bpy.data.objects.new(self.name, me)
        ob.matrix_world = self.frame
        bpy.context.scene.collection.objects.link(ob)
        return ob


def tris():
    return sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)


def export(name):
    os.makedirs(MODELS, exist_ok=True)
    for o in bpy.context.scene.objects:
        o.select_set(o.type == "MESH")
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_materials="EXPORT", export_image_format="NONE", export_yup=True)
    return "%s: %d triangles, %d objects, %d materials" % (name, tris(), len([o for o in bpy.context.scene.objects if o.type == "MESH"]), len(_mats))


def render(path, views, size=(960, 600), samples=20, ground=0.0, lens=50):
    """Pictures on the processor with three threads. views: (suffix, camera (x, f, z), aim (x, f, z))."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 3
    sc.render.resolution_x, sc.render.resolution_y = size
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.62, 0.74, 0.9, 1)
    bg.inputs[1].default_value = 0.8
    extra = []
    me = bpy.data.meshes.new("g")
    me.from_pydata([(-400, -400, ground), (400, -400, ground), (400, 400, ground), (-400, 400, ground)], [], [(0, 1, 2, 3)])
    me.materials.append(mat("#8b9079"))
    extra.append(bpy.data.objects.new("g", me))
    s = bpy.data.lights.new("s", "SUN")
    s.energy = 3.2
    s.angle = 0.02
    so = bpy.data.objects.new("s", s)
    so.rotation_euler = (math.radians(48), math.radians(12), math.radians(40))
    extra.append(so)
    cd = bpy.data.cameras.new("c")
    cd.lens = lens
    cd.clip_start = 0.02
    co = bpy.data.objects.new("c", cd)
    extra.append(co)
    for e in extra:
        sc.collection.objects.link(e)
    sc.camera = co
    for v in views:
        co.location = P(*v[1])
        co.rotation_euler = (P(*v[2]) - co.location).to_track_quat("-Z", "Y").to_euler()
        cd.lens = v[3] if len(v) > 3 else lens
        sc.render.filepath = "%s_%s.png" % (path, v[0])
        bpy.ops.render.render(write_still=True)
    for e in extra:
        bpy.data.objects.remove(e, do_unlink=True)
