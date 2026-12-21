# Shared Blender helpers for Medway Drive models (run headless: see tools/blender/build_assets.py).
#
# Axes: Blender x = game x (east), Blender -y = game z (south), Blender z = game height. The glTF exporter
# turns Blender Z-up into Godot Y-up, so a model exported here drops straight into the game.
# Building fronts face Blender -Y (game +Z); the game rotates each instance to its street.
#
# Material names are the game's own material keys (scripts/lm_chatham.gd TEX table, or "#rrggbb" plain
# colours). Names starting "tint_" are tinted per instance in game (doors, garden walls, bins), so one mesh
# can be repeated down a street without every house looking the same.
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(ROOT, "assets", "models")
PREVIEWS = os.path.join(HERE, "previews")
TEXDIR = os.path.join(ROOT, "assets", "tex")

# preview-only copy of the game's texture table: key -> (texture folder, metres per tile, mean colour)
GAME_TEX = {
    "ch_stock_g": ("stock_brick_gemini", 0.8, "#b8a273"),
    "ch_stock": ("yellow_brick", 0.6, "#b29a66"),
    "ch_brick_red": ("Bricks051", 0.6, "#a3472f"),
    "ch_brick_old": ("Bricks097", 0.6, "#7e4636"),
    "ch_slate": ("roof_slates_02", 0.4, "#585c64"),
    "ch_tile": ("clay_roof_tiles_02", 0.5, "#8a4a36"),
    "ch_render": ("Plaster001", 0.5, "#ecebe4"),
    "ch_pebble": ("Plaster001", 0.4, "#ddd6c4"),
    "ch_ashlar_lt": ("large_sandstone_blocks_01", 0.75, "#e2d6b8"),
    "ch_greystone": ("large_sandstone_blocks_01", 0.5, "#b4b1a6"),
    "ch_rag": ("castle_wall_slates", 0.33, "#857f72"),
    "ch_conc": ("Concrete048", 0.4, "#b9b5aa"),
    "ch_paving": ("PavingStones099", 0.5, "#9a9a92"),
    "ch_shed_blue": ("CorrugatedSteel005", 0.5, "#2c5f9c"),
    "ch_sheet_lt": ("CorrugatedSteel005", 0.5, "#c9ccce"),
    "ch_lawn": ("grass_bank_gemini", 0.35, "#5a7d3a"),
    "ch_timber": ("weatherboard_gemini", 0.5, "#5c4a3a"),
}

_mats = {}
TINT_PREVIEW = {"tint_door": "#24508f", "tint_wall": "#b8a273", "tint_bin": "#2a2d30"}


def reset():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    _mats.clear()


def _hex(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(key, col=None):
    """The material named `key` (made once). `col` is its flat colour ("#rrggbb"); for "#..." keys and
    textured keys it comes from the key itself."""
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.get(key) or bpy.data.materials.new(key)
    m.use_nodes = True
    if col is None:
        col = key if key.startswith("#") else TINT_PREVIEW.get(key) or GAME_TEX.get(key, (None, 0, "#bbbbbb"))[2]
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*_lin(_hex(col)), 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    if key in ("glass", "#1b2228"):
        bsdf.inputs["Roughness"].default_value = 0.08
    _mats[key] = m
    return m


def _obj(name, bm, key):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(mat(key))
    bpy.context.collection.objects.link(ob)
    return ob


def box(key, cx, cy, z0, sx, sy, sz, rot=0.0):
    """Box: centre (cx, cy) in plan, from height z0 up sz; sx along x, sy along y before turning `rot`."""
    if sx <= 0 or sy <= 0 or sz <= 0:
        return None
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz + sz * 0.5))
        c, s = math.cos(rot), math.sin(rot)
        v.co = Vector((cx + v.co.x * c - v.co.y * s, cy + v.co.x * s + v.co.y * c, z0 + v.co.z))
    return _obj("box", bm, key)


def beam(key, a, b, w, h=None, verts=0):
    """A straight member from point a to point b (3D): square w x h section, or round (radius w) if
    verts > 0. For braces, trusses, arms and anything not upright."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    if L < 1e-4:
        return None
    z = d / L
    x = z.cross(Vector((0, 0, 1)))
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    y = z.cross(x)
    bm = bmesh.new()
    if verts:
        bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=w, radius2=w, depth=L)
        for v in bm.verts:
            v.co = Vector((v.co.x, v.co.y, v.co.z + L / 2))
    else:
        bmesh.ops.create_cube(bm, size=1.0)
        hh = w if h is None else h
        for v in bm.verts:
            v.co = Vector((v.co.x * w, v.co.y * hh, (v.co.z + 0.5) * L))
    for v in bm.verts:
        v.co = a + x * v.co.x + y * v.co.y + z * v.co.z
    return _obj("beam", bm, key)


def prism(key, pts, z0, z1):
    """An upright prism on a plan outline."""
    bm = bmesh.new()
    r = [Vector(p) for p in pts]
    area = sum(r[i].x * r[(i + 1) % len(r)].y - r[(i + 1) % len(r)].x * r[i].y for i in range(len(r)))
    if area < 0:
        r.reverse()
    bot = [bm.verts.new((p.x, p.y, z0)) for p in r]
    top = [bm.verts.new((p.x, p.y, z1)) for p in r]
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    for i in range(len(r)):
        j = (i + 1) % len(r)
        bm.faces.new([bot[i], bot[j], top[j], top[i]])
    return _obj("prism", bm, key)


def poly(key, verts, faces):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bm.normal_update()
    return _obj("poly", bm, key)


def gable_roof(key, x0, x1, y0, y1, z, rise, over=0.3, thick=0.15, xover=None, axis="x"):
    """Pitched roof, ridge along x over the y range (axis="y": ridge along y over the x range), eaves at z,
    overhanging the eaves by `over` and the gables by `xover`."""
    if axis == "y":
        ob = gable_roof(key, y0, y1, x0, x1, z, rise, over, thick, xover)
        for v in ob.data.vertices:
            v.co = Vector((v.co.y, v.co.x, v.co.z))
        ob.data.flip_normals() if hasattr(ob.data, "flip_normals") else _flip(ob)
        return ob
    if xover is None:
        xover = over * 0.5
    ym = (y0 + y1) * 0.5
    a, b = x0 - xover, x1 + xover
    p, q = y0 - over, y1 + over
    k = rise / (ym - y0)
    ze = z - over * k
    v = [(a, p, ze), (b, p, ze), (b, ym, z + rise), (a, ym, z + rise), (a, q, ze), (b, q, ze),
         (a, p, ze - thick), (b, p, ze - thick), (b, ym, z + rise - thick), (a, ym, z + rise - thick),
         (a, q, ze - thick), (b, q, ze - thick)]
    f = [(0, 1, 2, 3), (3, 2, 5, 4), (6, 9, 8, 7), (9, 10, 11, 8), (0, 6, 7, 1), (4, 5, 11, 10),
         (0, 3, 9, 6), (3, 4, 10, 9), (1, 7, 8, 2), (2, 8, 11, 5)]
    return poly(key, v, f)


def _flip(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def gable_end(key, x, y0, y1, z, rise, t=0.3, axis="x"):
    """The triangular wall under a gable roof, at x, `t` thick (axis="y": a front gable at y, spanning
    x from y0 to y1)."""
    ym = (y0 + y1) * 0.5
    v = [(x - t / 2, y0, z), (x - t / 2, y1, z), (x - t / 2, ym, z + rise),
         (x + t / 2, y0, z), (x + t / 2, y1, z), (x + t / 2, ym, z + rise)]
    f = [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)]
    if axis == "y":
        v = [(b, a, c) for a, b, c in v]
        f = [tuple(reversed(q)) for q in f]
    ob = poly(key, v, f)
    return ob


def hip_roof(key, x0, x1, y0, y1, z, rise, over=0.3):
    """Hipped roof over a rectangle (ridge along the longer side; a pyramid if square)."""
    x0, x1, y0, y1 = x0 - over, x1 + over, y0 - over, y1 + over
    w, d = x1 - x0, y1 - y0
    h = min(w, d) * 0.5
    zr = z + rise
    if w >= d:
        r0, r1 = (x0 + h, (y0 + y1) / 2), (x1 - h, (y0 + y1) / 2)
    else:
        r0, r1 = ((x0 + x1) / 2, y0 + h), ((x0 + x1) / 2, y1 - h)
    zz = z - over * rise / h
    v = [(x0, y0, zz), (x1, y0, zz), (x1, y1, zz), (x0, y1, zz), (r0[0], r0[1], zr), (r1[0], r1[1], zr)]
    if w >= d:
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4), (3, 2, 1, 0)]
    else:
        f = [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (3, 2, 1, 0)]
    return poly(key, v, f)


def bay_roof(key, cx, y_wall, w_front, w_back, depth, z, rise):
    """Small hipped roof over a canted bay: back edge against the wall, front edge `depth` out (-y)."""
    yb, yf = y_wall, y_wall - depth
    top = (cx, y_wall - 0.05, z + rise)
    v = [(cx - w_back / 2 - 0.1, yb, z), (cx - w_front / 2 - 0.1, yf - 0.15, z), (cx + w_front / 2 + 0.1, yf - 0.15, z),
         (cx + w_back / 2 + 0.1, yb, z), (cx - w_back / 4, yb, z + rise), (cx + w_back / 4, yb, z + rise)]
    return poly(key, v, [(0, 1, 4), (1, 2, 5, 4), (2, 3, 5), (0, 4, 5, 3), (0, 3, 2, 1)])


def cyl(key, cx, cy, z0, h, r, verts=12, r_top=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r_top is None else r_top, depth=h)
    for v in bm.verts:
        v.co = Vector((cx + v.co.x, cy + v.co.y, z0 + h * 0.5 + v.co.z))
    return _obj("cyl", bm, key)


def arch(key, cx, y, z, r_in, r_out, depth, segs=8):
    """A semicircular arch ring standing in the x-z plane, centred at (cx, z), from y to y - depth."""
    v, f = [], []
    for i in range(segs + 1):
        a = math.pi * i / segs
        c, s = math.cos(a), math.sin(a)
        for yy in (y, y - depth):
            v.append((cx + c * r_in, yy, z + s * r_in))
            v.append((cx + c * r_out, yy, z + s * r_out))
    for i in range(segs):
        b = i * 4
        n = b + 4
        f += [(b + 2, n + 2, n + 3, b + 3), (b, b + 1, n + 1, n), (b + 1, b + 3, n + 3, n + 1), (b, n, n + 2, b + 2)]
    return poly(key, v, f)


def window(cx, y, z0, w, h, frame="#ecebe6", glass="#1b2228", bars=(1, 1), sill=None, depth=0.12):
    """A sash or casement window set `depth` into a wall whose face is at y (front faces -y)."""
    # glass laid just proud of the wall face (walls are solid boxes), frame and glazing bars over it
    box(glass, cx, y - 0.012, z0, w, 0.02, h)
    t = 0.07
    for dx in (-w / 2 + t / 2, w / 2 - t / 2):
        box(frame, cx + dx, y - 0.04, z0, t, 0.06, h)
    for zz in (z0, z0 + h - t):
        box(frame, cx, y - 0.04, zz, w, 0.06, t)
    nx, nz = bars
    for i in range(1, nx + 1):
        box(frame, cx - w / 2 + w * i / (nx + 1), y - 0.035, z0, 0.04, 0.04, h)
    for i in range(1, nz + 1):
        box(frame, cx, y - 0.035, z0 + h * i / (nz + 1), w, 0.04, 0.05)
    if sill:
        box(sill, cx, y - 0.05, z0 - 0.1, w + 0.25, 0.22, 0.1)


def finish(name, cam=(1.0, -1.25, 0.65), lens=50, preview=True, zoom=1.0):
    """Join everything into one object (one material slot per surface), export the .glb and render a
    preview PNG from direction `cam` (relative to the model's bounding box)."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        o.select_set(o.type == "MESH")
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    # merge duplicate material slots made by joining many parts
    bpy.ops.object.material_slot_remove_unused()
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(me)
    bm.free()
    os.makedirs(MODELS, exist_ok=True)
    out = os.path.join(MODELS, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True,
                              export_materials="EXPORT", export_image_format="NONE")
    info = "%s: %d verts, %d tris, %d materials" % (name, len(me.vertices), sum(len(p.vertices) - 2 for p in me.polygons), len(me.materials))
    if preview:
        render_preview(ob, name, cam, lens, zoom)
    return info


def _textured_preview():
    """Give the preview the game's own textures (box-projected in world metres, tinted to the game colour)."""
    import numpy as np
    for key, m in _mats.items():
        if key not in GAME_TEX:
            continue
        folder, per, col = GAME_TEX[key]
        path = os.path.join(TEXDIR, folder, "col.jpg")
        if not os.path.exists(path):
            continue
        img = bpy.data.images.load(path, check_existing=True)
        px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)[::7, :3]
        mean = px.mean(axis=0)
        want = _hex(col)
        ratio = [(want[i] / max(mean[i], 0.02)) ** 2.2 for i in range(3)]
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1.0 / per / 2.0,) * 3
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = img
        tx.projection = "BOX"
        tx.projection_blend = 0.25
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        mul.inputs[7].default_value = (*ratio, 1.0)
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
        nt.links.new(tx.outputs["Color"], mul.inputs[6])
        nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])


def render_preview(ob, name, cam_dir, lens, zoom=1.0):
    _textured_preview()
    sc = bpy.context.scene
    bpy.context.view_layer.update()
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = next((e for e in engines if "EEVEE" in e), "BLENDER_WORKBENCH")
    sc.render.resolution_x, sc.render.resolution_y = 1280, 800
    sc.render.film_transparent = False
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.75, 0.78, 0.82, 1)
    bg.inputs["Strength"].default_value = 0.9
    try:
        sc.view_settings.view_transform = "AgX"
    except Exception:
        pass
    bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    lo = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
    hi = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    mid = (lo + hi) * 0.5
    size = (hi - lo).length
    # ground
    bpy.ops.mesh.primitive_plane_add(size=size * 6, location=(mid.x, mid.y, lo.z - 0.01))
    g = bpy.context.active_object
    g.data.materials.append(mat("#c8c8c4"))
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.5
    sun.angle = 0.1
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    sc.collection.objects.link(so)
    cd = bpy.data.cameras.new("cam")
    cd.lens = lens
    co = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(co)
    d = Vector(cam_dir).normalized()
    co.location = mid + d * size * 1.75
    co.rotation_euler = (mid - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    bpy.context.view_layer.update()
    flat = [c for v in bb for c in v]
    loc, _ = co.camera_fit_coords(bpy.context.evaluated_depsgraph_get(), flat)
    co.location = mid + (Vector(loc) - mid) * 1.12 * zoom
    os.makedirs(PREVIEWS, exist_ok=True)
    sc.render.filepath = os.path.join(PREVIEWS, name + ".png")
    bpy.ops.render.render(write_still=True)
