# The Alexandra, Railway Street / Maidstone Road, Chatham: a four-storey Victorian corner pub in cream
# painted stucco with black string courses, black ground-floor fascia, moulded window surrounds, cornice,
# balustraded parapet and a tall chimney stack. Built on the mapped footprint (OpenStreetMap) and exported
# as glTF for Godot. Run: blender-launcher.exe --background --python tools/blender/alexandra.py
# Coordinates: Blender x = game x - OX, Blender y = -(game z - OZ), Blender z = height above Y0, so that the
# glTF (Y-up) node placed at (OX, Y0, OZ) in Godot lands on the map. Material names are swapped for the
# game's own textures on import (scripts/lm_chatham.gd).
import bpy, bmesh, math, os, traceback
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "models", "alexandra.glb")
LOG = os.path.join(HERE, "alexandra.log")

OX, OZ = -568.0, 995.0
FOOT = [(-570.7, 984.3), (-568.2, 983.5), (-562.5, 987.1), (-562.7, 1008.7), (-565.5, 1007.0), (-579.4, 998.6)]
# LIDAR ground at each FOOT point (Terrain.height, tools/probe.gd): the street rises 2.3 m to the south
GROUND = [18.35, 18.19, 18.11, 20.44, 20.26, 19.48]
Y0 = 18.3   # floor level: the ground at the north corner, where the doors face the Waghorn statue
# heights above Y0; the walls and plinth run down to BASE so nothing floats where the ground falls away
BASE = -1.8
PLINTH, GF_TOP, BANDS, CORNICE, TOP = 0.5, 4.4, [7.5, 10.6], 13.5, 15.0
STOREYS = [(4.4, 7.5), (7.5, 10.6), (10.6, 13.5)]
# the corner front toward the statue (FOOT[1]-FOOT[2]) carries a gable instead of the balustrade
GABLE_MID = ((-568.2 - 562.5) * 0.5, (983.5 + 987.1) * 0.5)
GABLE_RISE, GABLE_DEPTH = 3.6, 6.0


def mat(name, col):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*col, 1.0)
    return m


M = {
    "render": mat("alex_render", (0.85, 0.76, 0.52)),
    "band": mat("alex_band", (0.03, 0.035, 0.035)),
    "trim": mat("alex_trim", (0.88, 0.85, 0.74)),
    "glass": mat("alex_glass", (0.05, 0.07, 0.09)),
    "frame": mat("alex_frame", (0.92, 0.92, 0.9)),
    "fascia": mat("alex_fascia", (0.02, 0.02, 0.02)),
    "gold": mat("alex_gold", (0.75, 0.58, 0.2)),
    "slate": mat("alex_slate", (0.2, 0.21, 0.24)),
    "pot": mat("alex_pot", (0.45, 0.2, 0.12)),
}


def local(p):
    return Vector((p[0] - OX, -(p[1] - OZ)))


def ring():
    r = [local(p) for p in FOOT]
    area = sum(r[i].x * r[(i + 1) % len(r)].y - r[(i + 1) % len(r)].x * r[i].y for i in range(len(r)))
    if area < 0:
        r.reverse()
    return r   # counter-clockwise seen from above


def ground_at(p):
    """LIDAR ground above Y0 at the local point p, interpolated along the nearest footprint edge."""
    pts = [local(q) for q in FOOT]
    best, g = 1e9, 0.0
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-6)))
        d = (a + ab * t - p).length
        if d < best:
            best, g = d, GROUND[i] + (GROUND[(i + 1) % len(pts)] - GROUND[i]) * t
    return g - Y0


def gable(c, d, out, width):
    """Rendered gable on the wall face centred on c (2D, d along the wall, out outward): the triangular face
    from the cornice to the apex, a pitched slate roof running GABLE_DEPTH back into the building, raking
    copings and a round window."""
    z0 = CORNICE + 0.42
    zt = z0 + GABLE_RISE
    hw = width * 0.5
    back = -out * GABLE_DEPTH
    bm = bmesh.new()
    f = [bm.verts.new((*(c - d * hw), z0)), bm.verts.new((*(c + d * hw), z0)), bm.verts.new((*c, zt))]
    b = [bm.verts.new((*(c - d * hw + back), z0)), bm.verts.new((*(c + d * hw + back), z0)), bm.verts.new((*(c + back), zt))]
    bm.faces.new(f)
    bm.faces.new(list(reversed(b)))
    bm.faces.new([f[0], b[0], b[1], f[1]])
    me = bpy.data.meshes.new("gable")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("gable", me)
    ob.data.materials.append(M["render"])
    bpy.context.collection.objects.link(ob)
    # slate slopes, a little proud of the walls, overhanging the front
    ov = out * 0.35
    for s in (-1, 1):
        bm = bmesh.new()
        e0 = c + d * s * (hw + 0.35) + ov
        e1 = e0 + back - ov * 2
        r0 = c + ov
        r1 = r0 + back - ov * 2
        q = [bm.verts.new((*e0, z0 - 0.25)), bm.verts.new((*e1, z0 - 0.25)), bm.verts.new((*r1, zt + 0.25)), bm.verts.new((*r0, zt + 0.25))]
        bm.faces.new(q if s > 0 else list(reversed(q)))
        me = bpy.data.meshes.new("groof%d" % s)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new("groof%d" % s, me)
        ob.data.materials.append(M["slate"])
        bpy.context.collection.objects.link(ob)
        # raking coping on the gable face
        L = math.hypot(hw, GABLE_RISE)
        mid = c + d * s * hw * 0.5 + out * 0.12
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        cp = bpy.context.active_object
        cp.name = "coping%d" % s
        cp.data.materials.append(M["trim"])
        # along +d the s = +1 coping falls from the apex to the eave, the s = -1 one rises to it
        ang = math.atan2(GABLE_RISE, hw) * s
        from mathutils import Matrix
        rz = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
        ry = Matrix.Rotation(ang, 4, "Y")
        cp.matrix_world = Matrix.Translation((mid.x, mid.y, z0 + GABLE_RISE * 0.5 + 0.1)) @ rz @ ry @ Matrix.Diagonal((L + 0.3, 0.3, 0.22, 1.0))
    # string course across the base of the gable and a round window with a moulded ring
    box("gable_sill", c + out * 0.1, d, width + 0.3, 0.2, 0.25, M["trim"], z0 - 0.05)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.75, depth=0.12)
    w = bpy.context.active_object
    w.name = "gable_ring"
    w.data.materials.append(M["trim"])
    from mathutils import Matrix
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")
    w.matrix_world = Matrix.Translation((c.x + out.x * 0.06, c.y + out.y * 0.06, z0 + 1.45)) @ rot
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.55, depth=0.12)
    w = bpy.context.active_object
    w.name = "gable_glass"
    w.data.materials.append(M["glass"])
    w.matrix_world = Matrix.Translation((c.x + out.x * 0.1, c.y + out.y * 0.1, z0 + 1.45)) @ rot


def offset(r, d):
    """The ring pushed out by d metres (mitred corners)."""
    n = len(r)
    out = []
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        e1 = (b - a).normalized()
        e2 = (c - b).normalized()
        n1 = Vector((e1.y, -e1.x))
        n2 = Vector((e2.y, -e2.x))
        bis = (n1 + n2)
        if bis.length < 1e-6:
            bis = n1
        bis.normalize()
        k = d / max(0.35, bis.dot(n1))
        out.append(b + bis * k)
    return out


def prism(name, r, z0, z1, m):
    bm = bmesh.new()
    bot = [bm.verts.new((p.x, p.y, z0)) for p in r]
    top = [bm.verts.new((p.x, p.y, z1)) for p in r]
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    n = len(r)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([bot[i], bot[j], top[j], top[i]])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    bpy.context.collection.objects.link(ob)
    return ob


def box(name, c, along, sx, sz, sy, m, z0, faces="all"):
    """Box centred on c (2D) rotated to `along`, sx along, sy across (out of the wall), from z0 up sz.
    faces: "all"; "open" leaves out the back face against the wall; "front" is only the outward face (glass,
    glazing bars: nothing else of them can be seen)."""
    d = along.normalized()
    o = Vector((d.y, -d.x))          # outward from the wall (right of `along`)
    hx, hy = d * (sx * 0.5), o * (sy * 0.5)
    bm = bmesh.new()
    v = {}
    for i in (-1, 1):
        for j in (-1, 1):
            for k in (0, 1):
                p = c + hx * i + hy * j
                v[(i, j, k)] = bm.verts.new((p.x, p.y, z0 + sz * k))
    centre = Vector((c.x, c.y, z0 + sz * 0.5))

    def quad(keys):
        f = bm.faces.new([v[q] for q in keys])
        f.normal_update()
        mid = sum((x.co for x in f.verts), Vector()) / 4
        if f.normal.dot(mid - centre) < 0:
            f.normal_flip()
    quad([(-1, 1, 0), (1, 1, 0), (1, 1, 1), (-1, 1, 1)])          # outward face
    if faces != "front":
        quad([(-1, -1, 0), (-1, 1, 0), (-1, 1, 1), (-1, -1, 1)])  # ends
        quad([(1, -1, 0), (1, 1, 0), (1, 1, 1), (1, -1, 1)])
        quad([(-1, -1, 1), (-1, 1, 1), (1, 1, 1), (1, -1, 1)])    # top and bottom
        quad([(-1, -1, 0), (-1, 1, 0), (1, 1, 0), (1, -1, 0)])
        if faces == "all":
            quad([(-1, -1, 0), (1, -1, 0), (1, -1, 1), (-1, -1, 1)])   # back, against the wall
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    bpy.context.collection.objects.link(ob)
    return ob


def baluster(name, c, along, r, z0, h, m):
    """A square baluster turned 45 degrees to the rail: four sides, no ends (8 triangles)."""
    d = along.normalized()
    n = Vector((-d.y, d.x))
    corners = [c + d * r, c + n * r, c - d * r, c - n * r]
    bm = bmesh.new()
    lo = [bm.verts.new((p.x, p.y, z0)) for p in corners]
    hi = [bm.verts.new((p.x, p.y, z0 + h)) for p in corners]
    for i in range(4):
        j = (i + 1) % 4
        f = bm.faces.new([lo[i], lo[j], hi[j], hi[i]])
        f.normal_update()
        mid = (corners[i] + corners[j]) * 0.5 - c
        if Vector((f.normal.x, f.normal.y)).dot(mid) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    bpy.context.collection.objects.link(ob)
    return ob


def cyl(name, c, r, z0, h, m, verts=10):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(c.x, c.y, z0 + h * 0.5))
    ob = bpy.context.active_object
    ob.name = name
    ob.data.materials.append(m)
    return ob


def build():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    r = ring()
    n = len(r)
    prism("walls", r, BASE, CORNICE, M["render"])
    prism("plinth", offset(r, 0.06), BASE, PLINTH, M["band"])
    gm = local(GABLE_MID)
    prism("fascia", offset(r, 0.12), GF_TOP - 0.85, GF_TOP, M["fascia"])
    prism("fascia_cap", offset(r, 0.2), GF_TOP, GF_TOP + 0.12, M["trim"])
    for i, z in enumerate(BANDS):
        prism("band%d" % i, offset(r, 0.07), z - 0.3, z, M["band"])
    prism("cornice_lo", offset(r, 0.18), CORNICE, CORNICE + 0.18, M["trim"])
    prism("cornice", offset(r, 0.38), CORNICE + 0.18, CORNICE + 0.42, M["trim"])
    prism("roof", offset(r, -0.3), CORNICE + 0.42, CORNICE + 0.6, M["slate"])
    rail = offset(r, 0.12)
    for i in range(n):
        a, b = rail[i], rail[(i + 1) % n]
        L = (b - a).length
        d = (b - a).normalized()
        out = Vector((d.y, -d.x))
        wa, wb = r[i], r[(i + 1) % n]
        WL = (wb - wa).length
        wd = (wb - wa).normalized()
        wout = Vector((wd.y, -wd.x))
        if ((wa + wb) * 0.5 - gm).length < 0.5:
            # the corner front: a rendered gable over the cornice instead of the balustrade
            gable((wa + wb) * 0.5, wd, wout, WL + 0.36)
        else:
            # balustrade: plinth, balusters, handrail
            box("bal_base%d" % i, (a + b) * 0.5, d, L + 0.25, 0.18, 0.3, M["trim"], CORNICE + 0.42)
            box("bal_rail%d" % i, (a + b) * 0.5, d, L + 0.3, 0.14, 0.34, M["trim"], TOP - 0.14)
            cnt = max(2, int(L / 0.32))
            for k in range(cnt):
                t = (k + 0.5) / cnt
                if k % 8 == 0:
                    box("pier%d_%d" % (i, k), a + d * (L * t), d, 0.36, TOP - CORNICE - 0.6, 0.34, M["trim"], CORNICE + 0.6)
                else:
                    baluster("bal%d_%d" % (i, k), a + d * (L * t), d, 0.075, CORNICE + 0.6, TOP - CORNICE - 0.74, M["trim"])
        # windows on every face long enough to hold one
        if WL < 2.4:
            continue
        cols = max(1, int(WL / 3.3))
        for k in range(cols):
            c = wa + wd * (WL * (k + 0.5) / cols)
            for s, (z0, z1) in enumerate(STOREYS):
                h = (z1 - z0) * 0.55
                zb = z0 + (z1 - z0) * 0.18
                w = 1.05
                box("win%d_%d_%d" % (i, k, s), c + wout * 0.02, wd, w, h, 0.06, M["glass"], zb, "front")
                box("bar%d_%d_%d" % (i, k, s), c + wout * 0.05, wd, w, 0.06, 0.04, M["frame"], zb + h * 0.5, "front")
                box("mul%d_%d_%d" % (i, k, s), c + wout * 0.05, wd, 0.05, h, 0.04, M["frame"], zb, "front")
                # eared moulded surround, sill and a small cornice over the window
                for side in (-1, 1):
                    box("jamb%d_%d_%d_%d" % (i, k, s, side), c + wd * side * (w * 0.5 + 0.1) + wout * 0.07, wd, 0.2, h + 0.1, 0.14, M["trim"], zb - 0.05, "open")
                box("sill%d_%d_%d" % (i, k, s), c + wout * 0.1, wd, w + 0.5, 0.12, 0.22, M["trim"], zb - 0.17, "open")
                box("head%d_%d_%d" % (i, k, s), c + wout * 0.1, wd, w + 0.6, 0.18, 0.24, M["trim"], zb + h + 0.05, "open")
            # ground floor: tall pub windows standing on the local ground (the street climbs to the south),
            # black pilasters between them down to the ground
            gw = min(2.2, WL / cols - 0.6)
            gl = max(0.0, ground_at(c), ground_at(c - wd * gw * 0.5), ground_at(c + wd * gw * 0.5))
            gb = max(PLINTH + 0.3, gl + 0.45)
            gt = GF_TOP - 1.05
            if WL < 3.0:
                # the short splayed corner holds the door: black panelled leaves with a glazed top light
                box("door%d" % i, c + wout * 0.03, wd, 1.5, gt - gl, 0.08, M["fascia"], gl, "front")
                box("dlight%d" % i, c + wout * 0.08, wd, 1.3, 0.6, 0.04, M["glass"], gt - 0.75, "front")
                box("dstep%d" % i, c + wout * 0.3, wd, 1.9, 0.18, 0.6, M["trim"], gl - 0.05, "open")
            elif gt - gb > 0.9:
                box("gwin%d_%d" % (i, k), c + wout * 0.02, wd, gw, gt - gb, 0.06, M["glass"], gb, "front")
                if gt - gb > 2.0:
                    box("gmul%d_%d" % (i, k), c + wout * 0.05, wd, gw, 0.07, 0.04, M["frame"], gt - 0.7, "front")
                box("gsill%d_%d" % (i, k), c + wout * 0.08, wd, gw + 0.2, 0.1, 0.16, M["trim"], gb - 0.1, "open")
            # the real ground dips up to 0.5 m below the corner-to-corner line on the back face (FOOT[4]-FOOT[5]),
            # so the pilaster foot is sunk 1 m to stay buried instead of floating
            pl = max(BASE, ground_at(c + wd * (gw * 0.5 + 0.2)) - 1.0)
            box("gpil%d_%d" % (i, k), c + wd * (gw * 0.5 + 0.2) + wout * 0.06, wd, 0.3, GF_TOP - 0.85 - pl, 0.12, M["fascia"], pl, "open")
    # chimney stack on the back corner, with pots
    cpos = (r[3] * 0.7 + r[2] * 0.3)
    cin = (sum((p for p in r), Vector((0, 0))) / n - cpos).normalized()
    cpos = cpos + cin * 1.0
    box("stack", cpos, Vector((1, 0)), 2.4, 3.2, 0.9, M["render"], CORNICE)
    box("stack_cap", cpos, Vector((1, 0)), 2.7, 0.25, 1.15, M["trim"], CORNICE + 3.2)
    for k in range(4):
        cyl("pot%d" % k, cpos + Vector((-0.9 + k * 0.6, 0)), 0.14, CORNICE + 3.45, 0.7, M["pot"], 8)
    # join by material, so the game gets one mesh per surface
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.data.objects["walls"]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = "Alexandra"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_materials="EXPORT")
    return ob


try:
    o = build()
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    with open(LOG, "w") as f:
        f.write("ok %d verts %d faces %d tris -> %s\n" % (len(o.data.vertices), len(o.data.polygons), tris, OUT))
    import sys
    sys.path.insert(0, HERE)
    import kit
    kit.render_preview(o, "alexandra", (1.0, 1.6, 0.45), 50)
    with open(LOG, "a") as f:
        f.write("preview -> %s\n" % os.path.join(kit.PREVIEWS, "alexandra.png"))
except Exception:
    with open(LOG, "a") as f:
        f.write(traceback.format_exc())
